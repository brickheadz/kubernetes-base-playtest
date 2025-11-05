# Kubernetes Local Playtest Environment

A complete Kubernetes playground environment with PHP, Nginx, MySQL (master-slave replication), and Redis, designed to run locally using Kind (Kubernetes in Docker).

## 🎯 Features

- **PHP Application**: 3 replicas with Nginx serving a Hello World app
- **MySQL**: Master-slave replication with persistent storage
- **Redis**: 2 replicas for caching
- **Load Balancer**: Accessible via localhost (MetalLB + NodePort)
- **Sealed Secrets**: Secure secret management using Kubeseal
- **Kind**: Fully local, no external dependencies

## 🏗️ Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                          localhost:8080                             │
│                               ↓                                     │
│  ┌─────────────────────────────────────────────────────────────┐    │
│  │                    Kind Cluster                             │    │
│  │                                                             │    │
│  │  ┌────────────────────────────────────────────────────┐     │    │
│  │  │              LoadBalancer (MetalLB)                 │    │    │
│  │  │          IP: 172.19.255.200 (auto-detected)        │     │    │
│  │  └─────────────────┬───────────────────────────────────┘    │    │
│  │                    ↓                                        │    │
│  │  ┌─────────────────────────────────────────────────────┐    │    │
│  │  │         PHP Application (3 replicas)                │    │    │
│  │  │  ┌──────────────────────────────────────────────┐   │    │    │
│  │  │  │  Pod 1     │  Pod 2     │  Pod 3             │   │    │    │   
│  │  │  │ ┌────────┐ │ ┌────────┐ │ ┌────────┐         │   │    │    │
│  │  │  │ │ Nginx  │ │ │ Nginx  │ │ │ Nginx  │         │   │    │    │
│  │  │  │ │  :80   │ │ │  :80   │ │ │  :80   │         │   │    │    │
│  │  │  │ └───┬────┘ │ └───┬────┘ │ └───┬────┘         │   │    │    │
│  │  │  │     ↓      │     ↓      │     ↓              │   │    │    │
│  │  │  │ ┌────────┐ │ ┌────────┐ │ ┌────────┐         │   │    │    │
│  │  │  │ │PHP-FPM │ │ │PHP-FPM │ │ │PHP-FPM │         │   │    │    │
│  │  │  │ │ :9000  │ │ │ :9000  │ │ │ :9000  │         │   │    │    │
│  │  │  │ └────────┘ │ └────────┘ │ └────────┘         │   │    │    │
│  │  │  └──────────────────────────────────────────────┘   │    │    │
│  │  └──────────────┬─────────────┬────────────────────────┘    │    │
│  │                 ↓             ↓                             │    │
│  │  ┌──────────────────┐  ┌──────────────────┐                 │    │
│  │  │  MySQL Master    │  │  Redis Cluster   │                 │    │
│  │  │    :3306         │  │    :6379         │                 │    │
│  │  │  ┌────────────┐  │  │  ┌────────────┐  │                 │    │
│  │  │  │ mysql-     │  │  │  │ redis-0    │  │                 │    │
│  │  │  │ master-0   │  │  │  │            │  │                 │    │
│  │  │  │ (PV: 1Gi)  │  │  │  │ (PV: 500Mi)│  │                 │    │
│  │  │  └─────┬──────┘  │  │  └────────────┘  │                 │    │
│  │  │        │         │  │  ┌────────────┐  │                 │    │
│  │  │  Replication     │  │  │ redis-1    │  │                 │    │
│  │  │        ↓         │  │  │            │  │                 │    │
│  │  │  ┌────────────┐  │  │  │ (PV: 500Mi)│  │                 │    │
│  │  │  │ mysql-     │  │  │  └────────────┘  │                 │    │
│  │  │  │ slave-0    │  │  │                  │                 │    │
│  │  │  │ (PV: 1Gi)  │  │  │                  │                 │    │
│  │  │  │ (Read-Only)│  │  │                  │                 │    │
│  │  │  └────────────┘  │  │                  │                 │    │
│  │  └──────────────────┘  └──────────────────┘                 │    │
│  │                                                             │    │
│  │  Secrets (Sealed Secrets Controller)                        │    │
│  │  ├─ mysql-secret (root password, user, database)            │    │
│  │  └─ redis-secret (password)                                 │    │
│  │                                                             │    │
│  └─────────────────────────────────────────────────────────────┘    │
│                        namespace: local-playtest                    │
└─────────────────────────────────────────────────────────────────────┘
```

### Data Flow

1. **User Request** → `localhost:8080`
2. **Kind Port Mapping** → NodePort `30080`
3. **LoadBalancer (MetalLB)** → Distributes to PHP pods
4. **Nginx** → Proxies to PHP-FPM on same pod
5. **PHP-FPM** → Connects to:
   - MySQL Master (write operations)
   - Redis (caching/sessions)
6. **MySQL Replication** → Master → Slave (async)

## 📋 Prerequisites

Before you begin, ensure you have the following tools installed:

- [Docker](https://docs.docker.com/get-docker/) (20.10+)
- [Kind](https://kind.sigs.k8s.io/docs/user/quick-start/#installation) (0.20+)
- [kubectl](https://kubernetes.io/docs/tasks/tools/) (1.27+)
- [kubeseal](https://github.com/bitnami-labs/sealed-secrets#installation) (0.24+)

### Installing Kubeseal

**Linux/WSL:**
```bash
wget https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.24.0/kubeseal-0.24.0-linux-amd64.tar.gz
tar -xvzf kubeseal-0.24.0-linux-amd64.tar.gz
sudo install -m 755 kubeseal /usr/local/bin/kubeseal
```

**macOS:**
```bash
brew install kubeseal
```

**Windows (using WSL):** Follow the Linux instructions above.

## 🚀 Quick Start

### 1. Clone and Navigate to the Project

```bash
cd kubernetes-base-playtest
```

### 2. Run the Setup Script

The setup script automates the entire deployment process:

```bash
chmod +x setup.sh
./setup.sh
```

The script will:
1. Check for required tools
2. Create a Kind cluster
3. Install Sealed Secrets controller
4. Create the `local-playtest` namespace
5. Build and load the PHP Docker image
6. Create and apply sealed secrets
7. Deploy MySQL (master and slave)
8. Configure MySQL replication
9. Deploy Redis
10. Deploy the PHP application with Nginx
11. Deploy the LoadBalancer

### 3. Access the Application

Once deployment is complete, access the application at:

**http://localhost:8080**

The application supports two output formats:
- **HTML**: http://localhost:8080 (default)
- **JSON**: http://localhost:8080?format=json

![Application HTML Interface](docs/screenshots/html-output.png)

*The application displays instance ID, MySQL connection with recent health checks, and Redis connectivity status.*

## 🔐 Managing Secrets

### Understanding Sealed Secrets

Sealed Secrets allow you to encrypt Kubernetes secrets so they can be safely committed to Git. Only the cluster with the private key can decrypt them.

### Automatic Network Detection

The setup script automatically detects the Docker network used by Kind and configures MetalLB accordingly. This works across different environments (WSL, Linux, macOS).

If you need to manually reconfigure MetalLB:

```bash
chmod +x configure-metallb.sh
./configure-metallb.sh
```

This script will:
- Detect the Kind cluster's Docker network
- Calculate the appropriate IP range
- Generate and apply the MetalLB configuration

### Creating Secrets

1. **Edit the plain-text secret files** (these are examples, modify as needed):
   - `secrets/mysql-secret.yaml`
   - `secrets/redis-secret.yaml`

2. **Seal the secrets** using kubeseal:

```bash
# Seal MySQL secret
kubeseal --format=yaml < secrets/mysql-secret.yaml > k8s/mysql-sealed-secret.yaml

# Seal Redis secret
kubeseal --format=yaml < secrets/redis-secret.yaml > k8s/redis-sealed-secret.yaml
```

3. **Apply the sealed secrets**:

```bash
kubectl apply -f k8s/mysql-sealed-secret.yaml
kubectl apply -f k8s/redis-sealed-secret.yaml
```

### Important Security Notes

- **Never commit plain-text secrets** to Git
- The `secrets/` directory is gitignored
- Only commit sealed secrets (in `k8s/` directory)
- Sealed secrets are cluster-specific

## 📁 Project Structure

```
kubernetes-base-playtest/
├── app/
│   ├── Dockerfile              # PHP-FPM with MySQL and Redis extensions
│   ├── index.php              # PHP application with health checks
│   └── nginx.conf             # Nginx configuration
├── k8s/
│   ├── namespace.yaml         # local-playtest namespace
│   ├── storage-class.yaml     # Storage configuration
│   ├── mysql-master-configmap.yaml
│   ├── mysql-master.yaml      # MySQL master StatefulSet
│   ├── mysql-slave-configmap.yaml
│   ├── mysql-slave.yaml       # MySQL slave StatefulSet
│   ├── mysql-slave-init-configmap.yaml
│   ├── redis.yaml             # Redis StatefulSet (2 replicas)
│   ├── nginx-configmap.yaml   # Nginx configuration
│   ├── php-app.yaml           # PHP application Deployment (3 replicas)
│   ├── loadbalancer.yaml      # LoadBalancer Service (MetalLB)
│   ├── nodeport.yaml          # NodePort Service (for local access)
│   └── metallb-config.yaml    # MetalLB configuration (auto-generated)
├── secrets/
│   ├── mysql-secret.yaml      # Plain-text MySQL credentials (example)
│   ├── redis-secret.yaml      # Plain-text Redis credentials (example)
│   └── README.md
├── docs/
│   ├── README.md
│   └── screenshots/
│       ├── README.md
│       ├── generate-screenshot.js  # Automated screenshot generator
│       └── html-output.png    # Application screenshot (to be added)
├── kind-config.yaml           # Kind cluster configuration
├── setup.sh                   # Automated setup script
├── configure-metallb.sh       # MetalLB auto-configuration script
├── .gitignore
└── README.md                  # This file
```

## 🧪 Testing the Application

### View Application Output

**HTML Format:**
```bash
curl http://localhost:8080
```

**JSON Format:**
```bash
curl http://localhost:8080?format=json
```

The application displays:
- **Instance ID**: Pod hostname to identify which replica is serving
- **MySQL Information**: Connection status, version, and recent health checks
- **Redis Information**: Connection status, version, and recent health checks

### 📸 Application Screenshots

#### HTML Output
![HTML Output](docs/screenshots/html-output.png)

*The HTML interface shows a clean dashboard with instance information, MySQL connection details with recent health checks, and Redis connection status.*

#### JSON Output Example

```json
{
    "instance_id": "php-app-68ddcd7d65-7x77g",
    "timestamp": "2025-11-05 14:23:45",
    "mysql": {
        "status": "connected",
        "host": "mysql-master-0.mysql-master.local-playtest.svc.cluster.local",
        "database": "testdb",
        "version": "8.0.35",
        "recent_checks": [
            {
                "id": "15",
                "instance_id": "php-app-68ddcd7d65-7x77g",
                "check_time": "2025-11-05 14:23:45"
            },
            {
                "id": "14",
                "instance_id": "php-app-68ddcd7d65-ktpb6",
                "check_time": "2025-11-05 14:23:32"
            },
            {
                "id": "13",
                "instance_id": "php-app-68ddcd7d65-x4845",
                "check_time": "2025-11-05 14:23:18"
            },
            {
                "id": "12",
                "instance_id": "php-app-68ddcd7d65-7x77g",
                "check_time": "2025-11-05 14:23:05"
            },
            {
                "id": "11",
                "instance_id": "php-app-68ddcd7d65-ktpb6",
                "check_time": "2025-11-05 14:22:51"
            }
        ]
    },
    "redis": {
        "status": "connected",
        "host": "redis-0.redis.local-playtest.svc.cluster.local",
        "version": "7.2.3",
        "test_key": "health_check:php-app-68ddcd7d65-7x77g:1730818425",
        "test_value": {
            "instance_id": "php-app-68ddcd7d65-7x77g",
            "timestamp": 1730818425
        },
        "recent_checks": [
            {
                "instance_id": "php-app-68ddcd7d65-7x77g",
                "timestamp": 1730818425
            },
            {
                "instance_id": "php-app-68ddcd7d65-ktpb6",
                "timestamp": 1730818412
            },
            {
                "instance_id": "php-app-68ddcd7d65-x4845",
                "timestamp": 1730818398
            },
            {
                "instance_id": "php-app-68ddcd7d65-7x77g",
                "timestamp": 1730818385
            },
            {
                "instance_id": "php-app-68ddcd7d65-ktpb6",
                "timestamp": 1730818371
            }
        ]
    }
}
```

**Key Features in Output:**
- ✅ **Load Balancing Visible**: Different `instance_id` values in recent checks show requests hitting different replicas
- ✅ **MySQL Connectivity**: Version info and live query results
- ✅ **Redis Connectivity**: Key-value operations and data retrieval
- ✅ **Timestamps**: Track when each replica handled requests

### Verify MySQL Replication

**Check Master Status:**
```bash
kubectl exec -n local-playtest mysql-master-0 -- \
  mysql -u root -prootpassword123 -e "SHOW MASTER STATUS"
```

**Check Slave Status:**
```bash
kubectl exec -n local-playtest mysql-slave-0 -- \
  mysql -u root -prootpassword123 -e "SHOW SLAVE STATUS\G"
```

Look for:
- `Slave_IO_Running: Yes`
- `Slave_SQL_Running: Yes`
- `Seconds_Behind_Master: 0` (or small number)

**Test Replication:**
```bash
# Insert data on master
kubectl exec -n local-playtest mysql-master-0 -- \
  mysql -u root -prootpassword123 testdb -e "INSERT INTO health_check (instance_id, check_time) VALUES ('manual-test', NOW())"

# Verify on slave
kubectl exec -n local-playtest mysql-slave-0 -- \
  mysql -u root -prootpassword123 testdb -e "SELECT * FROM health_check ORDER BY id DESC LIMIT 5"
```

### Verify Redis

**Check Redis Connection:**
```bash
kubectl exec -n local-playtest redis-0 -- \
  redis-cli -a redispassword123 ping
```

**View Redis Keys:**
```bash
kubectl exec -n local-playtest redis-0 -- \
  redis-cli -a redispassword123 keys "health_check:*"
```

### View Pod Replicas

**Check all pods:**
```bash
kubectl get pods -n local-playtest -o wide
```

You should see:
- 3 PHP application pods
- 1 MySQL master pod
- 1 MySQL slave pod
- 2 Redis pods

**Watch pods in real-time:**
```bash
kubectl get pods -n local-playtest -w
```

## 🛠️ Useful Commands

### Viewing Logs

**PHP Application:**
```bash
kubectl logs -n local-playtest -l app=php-app -c php-fpm --tail=50
kubectl logs -n local-playtest -l app=php-app -c nginx --tail=50
```

**MySQL Master:**
```bash
kubectl logs -n local-playtest mysql-master-0
```

**MySQL Slave:**
```bash
kubectl logs -n local-playtest mysql-slave-0
```

**Redis:**
```bash
kubectl logs -n local-playtest redis-0
```

### Accessing Pods

**PHP Application:**
```bash
kubectl exec -it -n local-playtest deployment/php-app -c php-fpm -- sh
```

**MySQL Master:**
```bash
kubectl exec -it -n local-playtest mysql-master-0 -- bash
```

**Redis:**
```bash
kubectl exec -it -n local-playtest redis-0 -- sh
```

### Scaling

**Scale PHP application:**
```bash
kubectl scale deployment php-app -n local-playtest --replicas=5
```

**Scale Redis:**
```bash
kubectl scale statefulset redis -n local-playtest --replicas=3
```

### Restart Deployments

**Restart PHP application:**
```bash
kubectl rollout restart deployment php-app -n local-playtest
```

## 🔄 Updating the Application

### Update PHP Code

1. Modify `app/index.php`
2. Update the ConfigMap:
```bash
kubectl create configmap php-code --from-file=app/index.php -n local-playtest --dry-run=client -o yaml | kubectl apply -f -
```
3. Restart the application:
```bash
kubectl rollout restart deployment php-app -n local-playtest
```

### Rebuild Docker Image

```bash
# Rebuild image
docker build -t php-app:latest ./app

# Load into Kind
kind load docker-image php-app:latest --name playtest-cluster

# Restart deployment
kubectl rollout restart deployment php-app -n local-playtest
```

## 🔧 Advanced Configuration

### Manual MetalLB Configuration

If you need to reconfigure MetalLB for a different network:

```bash
# Run the auto-detection script
chmod +x configure-metallb.sh
./configure-metallb.sh

# Or manually edit k8s/metallb-config.yaml and apply
kubectl apply -f k8s/metallb-config.yaml
```

### Custom Network Ranges

The setup script uses `.255.200-.255.250` within your Docker network. To customize:

1. Edit `configure-metallb.sh` and modify `IP_RANGE_START` and `IP_RANGE_END`
2. Or manually edit `k8s/metallb-config.yaml`

## 🧹 Cleanup

### Delete the Entire Cluster

```bash
kind delete cluster --name playtest-cluster
```

### Delete Only the Namespace

```bash
kubectl delete namespace local-playtest
```

## 🐛 Troubleshooting

### Pods Not Starting

**Check pod status:**
```bash
kubectl get pods -n local-playtest
kubectl describe pod <pod-name> -n local-playtest
```

**Check events:**
```bash
kubectl get events -n local-playtest --sort-by='.lastTimestamp'
```

### MySQL Replication Issues

**Reset replication on slave:**
```bash
kubectl exec -n local-playtest mysql-slave-0 -- mysql -u root -prootpassword123 -e "STOP SLAVE; RESET SLAVE; START SLAVE;"
```

**Manually reconfigure replication:**
```bash
kubectl exec -n local-playtest mysql-slave-0 -- bash /docker-entrypoint-initdb.d/init-slave.sh
```

### LoadBalancer Not Accessible

**Check service status:**
```bash
kubectl get svc -n local-playtest php-app-lb
```

**Port forwarding as alternative:**
```bash
kubectl port-forward -n local-playtest deployment/php-app 8080:80
```

### Secrets Not Found

If you get "secret not found" errors:

```bash
# Apply plain secrets (for testing only)
kubectl apply -f secrets/mysql-secret.yaml
kubectl apply -f secrets/redis-secret.yaml

# Or create sealed secrets
kubeseal --format=yaml < secrets/mysql-secret.yaml > k8s/mysql-sealed-secret.yaml
kubectl apply -f k8s/mysql-sealed-secret.yaml
```

### Docker Image Not Found

```bash
# Rebuild and reload image
docker build -t php-app:latest ./app
kind load docker-image php-app:latest --name playtest-cluster
kubectl rollout restart deployment php-app -n local-playtest
```

## 📚 Architecture

### Components

1. **PHP Application (3 replicas)**
   - PHP-FPM 8.2 with PDO MySQL and Redis extensions
   - Nginx as web server
   - Health checks for MySQL and Redis
   - ConfigMap for application code

2. **MySQL (Master-Slave)**
   - Master: Single StatefulSet with persistent storage
   - Slave: Single StatefulSet with replication configured
   - Binary log replication
   - Persistent volumes for data

3. **Redis (2 replicas)**
   - StatefulSet with persistent storage
   - Password-protected
   - Used for caching and session storage

4. **LoadBalancer**
   - MetalLB integration via Kind
   - Exposes application on localhost:8080

### Network Flow

```
User -> LoadBalancer (localhost:8080)
  -> Nginx (port 80)
    -> PHP-FPM (port 9000)
      -> MySQL Master (port 3306)
      -> Redis (port 6379)
```

### Storage

- **MySQL Master**: 1Gi persistent volume
- **MySQL Slave**: 1Gi persistent volume
- **Redis**: 500Mi persistent volume per replica

## 🤝 Contributing

Feel free to open issues or submit pull requests for improvements!

## 📄 License

This project is open source and available under the MIT License.

## 🙏 Acknowledgments

- [Kind](https://kind.sigs.k8s.io/) - Kubernetes in Docker
- [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets) - Encrypted Kubernetes secrets
- [MySQL](https://www.mysql.com/) - Database
- [Redis](https://redis.io/) - In-memory data store
- [PHP](https://www.php.net/) - Server-side scripting
- [Nginx](https://www.nginx.com/) - Web server
