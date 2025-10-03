#!/usr/bin/env bash
set -eo pipefail
KIND_VERSION='0.30.0'
CLUSTER_NAME='my-cluster'
KUBEPROXY_REPLACEMENT=true
HELM_INSTALL=true
CILIUM_INGRESS=true
CILIUM_CLI_VERSION=$(curl -s https://raw.githubusercontent.com/cilium/cilium-cli/main/stable.txt)

case $(uname -m) in
	x86_64) CPU_ARCH=amd64 ;;
	aarch64) CPU_ARCH=arm64 ;;
	*)
		echo "Wrong architecture $(uname -m)"
		exit 1
		;;
esac

command_exists() {
	command -v "$1" &>/dev/null
}

if ! command_exists podman; then
   sudo yum install -y podman bash-completion yq;
fi

if ! grep -q "alias k=kubectl" ~/.bashrc; then
    echo "echo '# Kubernetes alias and completion' >> ~/.bashrc"
    echo "echo 'source /usr/share/bash-completion/bash_completion' >> ~/.bashrc"
    echo "echo 'alias k=kubectl' >> ~/.bashrc"
    echo "echo 'complete -o default -F __start_kubectl k' >> ~/.bashrc"
    source ~/.bashrc
fi

if  ! command_exists kubectl; then 
   curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/$CPU_ARCH/kubectl"
   chmod +x kubectl
   mkdir -p ~/.local/bin
   mv ./kubectl ~/.local/bin/kubectl
fi

if ! command_exists kind; then 
   curl -Lo ./kind https://kind.sigs.k8s.io/dl/$KIND_VERSION/kind-linux-$CPU_ARCH
   chmod +x ./kind
   sudo mv ./kind /usr/local/kind
fi


if [ ! -f "kind.config" ]; then 
   curl -L https://raw.githubusercontent.com/cilium/cilium/1.18.2/Documentation/installation/kind-config.yaml -o kind.config
fi

if ! kubectl get node $CLUSTER_NAME-control-plane &>/dev/null; then
    kind create cluster --config=./kind.config
    kubectl config use-context kind-$CLUSTER_NAME
fi

if $KUBEPROXY_REPLACEMENT; then
   sed -i -e 's/#kubeProxyReplacement: "false"/kubeProxyReplacement: "true"/g' values.yaml
   sed -i -e "s/k8sServiceHost: \"\"/k8sServiceHost: \"$CLUSTER_NAME-control-plane\"/g" values.yaml
   sed -i -e 's/k8sServicePort: ""/k8sServicePort: "6443"/g' values.yaml
fi

if $CILIUM_INGRESS; then
  if ! $KUBEPROXY_REPLACEMENT; then
  sed -i -e 's/

if ! command_exists cilium && ! $HELM_INSTALL; then
   curl -L --fail --remote-name-all https://github.com/cilium/cilium-cli/releases/download/${CILIUM_CLI_VERSION}/cilium-linux-${CPU_ARCH}.tar.gz{,.sha256sum}
   sha256sum --check cilium-linux-${CPU_ARCH}.tar.gz.sha256sum
   sudo tar xzvfC cilium-linux-${CPU_ARCH}.tar.gz /usr/local/bin/
   rm cilium-linux-${CPU_ARCH}.tar.gz{,.sha256sum}
   cilium install --values values.yaml --wait
elif $HELM_INSTALL; then
   if ! command_exists helm; then
     curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
     chmod 700 get_helm.sh
     ./get_helm.sh
     rm ./get_helm.sh
   fi
   helm repo add cilium https://helm.cilium.io/
   helm install cilium cilium/cilium --namespace kube-system -f values.yaml
fi
