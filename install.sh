#!/usr/bin/env bash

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
   sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
   chmod +x kubectl
   mkdir -p ~/.local/bin
   mv ./kubectl ~/.local/bin/kubectl
fi

if ! which kind &>/dev/null; then 
   curl -Lo ./kind https://kind.sigs.k8s.io/dl/v0.30.0/kind-linux-$CPU_ARCH
   chmod +x ./kind
   sudo mv ./kind /usr/bin/kind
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
   sudo tar xzvfC cilium-linux-${CPU_ARCH}.tar.gz /usr/bin
   rm cilium-linux-${CPU_ARCH}.tar.gz{,.sha256sum}
fi

if ! cilium status &>/dev/null; then
	cilium install --values values.yaml --wait
fi


