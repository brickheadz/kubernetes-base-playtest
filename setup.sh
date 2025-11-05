#!/bin/bash

set -e

echo "=========================================="
echo "Kubernetes Playtest Environment Setup"
echo "=========================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Check if kind is installed
if ! command -v kind &> /dev/null; then
    echo -e "${RED}Error: kind is not installed${NC}"
    echo "Please install kind: https://kind.sigs.k8s.io/docs/user/quick-start/#installation"
    exit 1
fi

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}Error: kubectl is not installed${NC}"
    echo "Please install kubectl: https://kubernetes.io/docs/tasks/tools/"
    exit 1
fi

# Check if docker is installed
if ! command -v docker &> /dev/null; then
    echo -e "${RED}Error: docker is not installed${NC}"
    echo "Please install docker: https://docs.docker.com/get-docker/"
    exit 1
fi

# Check if kubeseal is installed
if ! command -v kubeseal &> /dev/null; then
    echo -e "${YELLOW}Warning: kubeseal is not installed${NC}"
    echo "You will need kubeseal to create sealed secrets"
    echo "Install it from: https://github.com/bitnami-labs/sealed-secrets#installation"
    echo ""
    read -p "Continue without kubeseal? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

echo -e "${GREEN}✓ All required tools are installed${NC}"
echo ""

# Create kind cluster
echo "Step 1: Creating kind cluster..."
if kind get clusters | grep -q "playtest-cluster"; then
    echo -e "${YELLOW}Cluster 'playtest-cluster' already exists${NC}"
    read -p "Do you want to delete and recreate it? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        kind delete cluster --name playtest-cluster
        kind create cluster --name playtest-cluster --config kind-config.yaml
        echo -e "${GREEN}✓ Cluster recreated${NC}"
    fi
else
    kind create cluster --name playtest-cluster --config kind-config.yaml
    echo -e "${GREEN}✓ Cluster created${NC}"
fi
echo ""

# Set kubectl context
echo "Step 2: Setting kubectl context..."
kubectl config use-context kind-playtest-cluster
echo -e "${GREEN}✓ Context set${NC}"
echo ""

# Install sealed-secrets controller
echo "Step 3: Installing Sealed Secrets controller..."
kubectl apply -f https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.24.0/controller.yaml
echo "Waiting for sealed-secrets controller to be ready..."
kubectl wait --for=condition=available --timeout=120s deployment/sealed-secrets-controller -n kube-system || true
echo -e "${GREEN}✓ Sealed Secrets controller installed${NC}"
echo ""

# Install MetalLB
echo "Step 3.5: Installing MetalLB..."
kubectl apply -f https://raw.githubusercontent.com/metallb/metallb/v0.13.12/config/manifests/metallb-native.yaml
echo "Waiting for MetalLB controller to be ready..."
kubectl wait --for=condition=available --timeout=120s deployment/controller -n metallb-system || true
sleep 10
echo -e "${GREEN}✓ MetalLB installed${NC}"

# Configure MetalLB with auto-detected network
echo "Step 3.6: Configuring MetalLB..."
echo "Detecting Docker network for Kind cluster..."
KIND_NETWORK=$(docker inspect playtest-cluster-control-plane 2>/dev/null | grep '"NetworkMode"' | awk -F'"' '{print $4}')
NETWORK_SUBNET=$(docker network inspect "$KIND_NETWORK" 2>/dev/null | grep '"Subnet"' | awk -F'"' '{print $4}' | head -1)
NETWORK_PREFIX=$(echo "$NETWORK_SUBNET" | cut -d'.' -f1-2)
IP_RANGE_START="${NETWORK_PREFIX}.255.200"
IP_RANGE_END="${NETWORK_PREFIX}.255.250"
echo "Detected IP range: ${IP_RANGE_START}-${IP_RANGE_END}"

# Create MetalLB configuration dynamically
cat > /tmp/metallb-config.yaml <<EOF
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

kubectl apply -f /tmp/metallb-config.yaml
echo -e "${GREEN}✓ MetalLB configured with IP range ${IP_RANGE_START}-${IP_RANGE_END}${NC}"
echo ""

# Create namespace
echo "Step 4: Creating namespace 'local-playtest'..."
kubectl apply -f k8s/namespace.yaml
echo -e "${GREEN}✓ Namespace created${NC}"
echo ""

# Build PHP application Docker image
echo "Step 5: Building PHP application Docker image..."
docker build -t php-app:latest ./app
echo -e "${GREEN}✓ Docker image built${NC}"
echo ""

# Load image into kind cluster
echo "Step 6: Loading Docker image into kind cluster..."
kind load docker-image php-app:latest --name playtest-cluster
echo -e "${GREEN}✓ Image loaded into cluster${NC}"
echo ""

# Create sealed secrets
echo "Step 7: Creating sealed secrets..."
if command -v kubeseal &> /dev/null; then
    echo "Sealing MySQL secret..."
    kubeseal --format=yaml < secrets/mysql-secret.yaml > k8s/mysql-sealed-secret.yaml
    echo -e "${GREEN}✓ MySQL sealed secret created${NC}"
    
    echo "Sealing Redis secret..."
    kubeseal --format=yaml < secrets/redis-secret.yaml > k8s/redis-sealed-secret.yaml
    echo -e "${GREEN}✓ Redis sealed secret created${NC}"
    
    echo "Applying sealed secrets..."
    kubectl apply -f k8s/mysql-sealed-secret.yaml
    kubectl apply -f k8s/redis-sealed-secret.yaml
    echo -e "${GREEN}✓ Sealed secrets applied${NC}"
else
    echo -e "${YELLOW}Kubeseal not installed, applying plain secrets (NOT RECOMMENDED FOR PRODUCTION)${NC}"
    kubectl apply -f secrets/mysql-secret.yaml
    kubectl apply -f secrets/redis-secret.yaml
    echo -e "${GREEN}✓ Plain secrets applied${NC}"
fi
echo ""

# Apply storage class
echo "Step 8: Applying storage class..."
kubectl apply -f k8s/storage-class.yaml || echo -e "${YELLOW}Note: Using default storage class${NC}"
echo ""

# Deploy MySQL
echo "Step 9: Deploying MySQL (master and slave)..."
kubectl apply -f k8s/mysql-master-configmap.yaml
kubectl apply -f k8s/mysql-slave-configmap.yaml
kubectl apply -f k8s/mysql-slave-init-configmap.yaml
kubectl apply -f k8s/mysql-master.yaml

echo "Waiting for MySQL master to be ready..."
kubectl wait --for=condition=ready pod -l app=mysql-master -n local-playtest --timeout=180s

kubectl apply -f k8s/mysql-slave.yaml

echo "Waiting for MySQL slave to be ready..."
kubectl wait --for=condition=ready pod -l app=mysql-slave -n local-playtest --timeout=180s

echo -e "${GREEN}✓ MySQL deployed${NC}"
echo ""

# Setup MySQL replication
echo "Step 10: Setting up MySQL replication..."
sleep 10
kubectl exec -n local-playtest mysql-slave-0 -- bash /docker-entrypoint-initdb.d/init-slave.sh || echo -e "${YELLOW}Note: Replication setup may need manual verification${NC}"
echo -e "${GREEN}✓ MySQL replication configured${NC}"
echo ""

# Deploy Redis
echo "Step 11: Deploying Redis..."
kubectl apply -f k8s/redis.yaml
echo "Waiting for Redis to be ready..."
kubectl wait --for=condition=ready pod -l app=redis -n local-playtest --timeout=120s
echo -e "${GREEN}✓ Redis deployed${NC}"
echo ""

# Create PHP code ConfigMap
echo "Step 12: Creating PHP application ConfigMap..."
kubectl create configmap php-code --from-file=app/index.php -n local-playtest --dry-run=client -o yaml | kubectl apply -f -
echo -e "${GREEN}✓ PHP ConfigMap created${NC}"
echo ""

# Deploy Nginx configuration
echo "Step 13: Deploying Nginx configuration..."
kubectl apply -f k8s/nginx-configmap.yaml
echo -e "${GREEN}✓ Nginx configuration deployed${NC}"
echo ""

# Deploy PHP application
echo "Step 14: Deploying PHP application with Nginx..."
kubectl apply -f k8s/php-app.yaml
echo "Waiting for PHP application to be ready..."
kubectl wait --for=condition=available --timeout=120s deployment/php-app -n local-playtest
echo -e "${GREEN}✓ PHP application deployed${NC}"
echo ""

# Deploy LoadBalancer
echo "Step 15: Deploying LoadBalancer..."
kubectl apply -f k8s/loadbalancer.yaml
echo -e "${GREEN}✓ LoadBalancer deployed${NC}"

# Deploy NodePort (for local access via Kind port mapping)
echo "Step 15.5: Deploying NodePort service for local access..."
kubectl apply -f k8s/nodeport.yaml
echo -e "${GREEN}✓ NodePort service deployed${NC}"
echo ""

echo "=========================================="
echo -e "${GREEN}Setup Complete!${NC}"
echo "=========================================="
echo ""
echo "Your application is now running!"
echo ""
echo "Access the application at: http://localhost:8080"
echo ""
echo "Useful commands:"
echo "  kubectl get pods -n local-playtest              # View all pods"
echo "  kubectl get services -n local-playtest          # View all services"
echo "  kubectl logs -n local-playtest <pod-name>       # View pod logs"
echo "  kubectl exec -it -n local-playtest <pod-name> -- bash  # Access pod shell"
echo ""
echo "To verify MySQL replication:"
echo "  kubectl exec -n local-playtest mysql-master-0 -- mysql -u root -prootpassword123 -e 'SHOW MASTER STATUS'"
echo "  kubectl exec -n local-playtest mysql-slave-0 -- mysql -u root -prootpassword123 -e 'SHOW SLAVE STATUS\\G'"
echo ""
echo "To delete the cluster:"
echo "  kind delete cluster --name playtest-cluster"
echo ""
