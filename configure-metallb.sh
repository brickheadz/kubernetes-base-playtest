#!/bin/bash

# Script to automatically configure MetalLB with the correct Docker network range

set -e

echo "Detecting Docker network for Kind cluster..."

# Get the Docker network used by Kind
KIND_NETWORK=$(docker inspect playtest-cluster-control-plane 2>/dev/null | grep '"NetworkMode"' | awk -F'"' '{print $4}')

if [ -z "$KIND_NETWORK" ]; then
    echo "Error: Could not find Kind cluster network. Is the cluster running?"
    exit 1
fi

echo "Found network: $KIND_NETWORK"

# Get the network subnet
NETWORK_SUBNET=$(docker network inspect "$KIND_NETWORK" 2>/dev/null | grep '"Subnet"' | awk -F'"' '{print $4}' | head -1)

if [ -z "$NETWORK_SUBNET" ]; then
    echo "Error: Could not determine network subnet"
    exit 1
fi

echo "Network subnet: $NETWORK_SUBNET"

# Extract the network prefix (e.g., 172.19.0.0/16 -> 172.19)
NETWORK_PREFIX=$(echo "$NETWORK_SUBNET" | cut -d'.' -f1-2)

# Create IP range for MetalLB (using .255.200-.255.250)
IP_RANGE_START="${NETWORK_PREFIX}.255.200"
IP_RANGE_END="${NETWORK_PREFIX}.255.250"

echo "MetalLB IP range: ${IP_RANGE_START}-${IP_RANGE_END}"

# Create MetalLB configuration
cat > k8s/metallb-config.yaml <<EOF
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: default-pool
  namespace: metallb-system
spec:
  addresses:
  - ${IP_RANGE_START}-${IP_RANGE_END}
---
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: default-l2
  namespace: metallb-system
spec:
  ipAddressPools:
  - default-pool
EOF

echo "✓ MetalLB configuration created at k8s/metallb-config.yaml"
echo ""
echo "To apply the configuration, run:"
echo "  kubectl apply -f k8s/metallb-config.yaml"
