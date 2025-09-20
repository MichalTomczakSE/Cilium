#!/usr/bin/env bash

HELM_INSTALL=true
CILIUM_CLI_VERSION=$(curl -s https://raw.githubusercontent.com/cilium/cilium-cli/main/stable.txt)

CPU_ARCH=$(uname -m)
if [ "$(uname -m)" = "x86_64" ]; then CPU_ARCH=amd64; else CPU_ARCH=arm64; fi

for i in go podman; do 
	if ! which $i &>/dev/null; then
		sudo yum install -y $i;
	fi
done

if ! which kind &>/dev/null; then 
	go install sigs.k8s.io/kind@v0.30.0go install sigs.k8s.io/kind@v0.30.0
fi

if  ! which kubectl &>/dev/null; then 
   curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/$CPU_ARCH/kubectl"
   chmod +x kubectl
   mkdir -p ~/.local/bin
   mv ./kubectl ~/.local/bin/kubectl
fi

if ! which kind &>/dev/null; then 
   curl -Lo ./kind https://kind.sigs.k8s.io/dl/v0.30.0/kind-linux-$CPU_ARCH
   chmod +x ./kind
   sudo mv ./kind /usr/local/kind
fi


if [ ! -f "kind.config" ]; then 
   curl -LO https://raw.githubusercontent.com/cilium/cilium/1.18.2/Documentation/installation/kind-config.yaml
fi

if ! kubectl get node my-cluster-control-plane &>/dev/null; then
    kind create cluster --config=./kind.config
    kubectl config use-context kind-my-cluster
fi

if ! which cilium &>/dev/null; then
   curl -L --fail --remote-name-all https://github.com/cilium/cilium-cli/releases/download/${CILIUM_CLI_VERSION}/cilium-linux-${CPU_ARCH}.tar.gz{,.sha256sum}
   sha256sum --check cilium-linux-${CPU_ARCH}.tar.gz.sha256sum
   sudo tar xzvfC cilium-linux-${CPU_ARCH}.tar.gz /usr/local/bin/
   rm cilium-linux-${CPU_ARCH}.tar.gz{,.sha256sum}
fi

if ! which helm &>/dev/null && $HELM_INSTALL; then
	curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
	chmod 700 get_helm.sh
	./get_helm.sh
	rm ./get_helm.sh
fi

if ! which helm &>/dev/null && $HELM_INSTALL; then
	helm repo add cilium https://helm.cilium.io/
	helm install cilium cilium/cilium --namespace kube-system -f values.yaml
fi

if ! cilium status &>/dev/null && $HELM_INSTALL; then
	cilium install --values values.yaml --wait
fi
