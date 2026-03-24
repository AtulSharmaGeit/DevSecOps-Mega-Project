# 🚀 DevSecOps Capstone Project

## 📌 Project Overview
Designed and deployed a **production-grade DevSecOps ecosystem** on AWS for a cloud-native **.NET application**.  
This project integrates **CI/CD pipelines, security scanning, monitoring, artifact management, and secret management** to demonstrate real-world DevSecOps practices.

---

## 🏗️ Architecture
- **Infrastructure:** AWS EKS provisioned via Terraform (custom VPC, multi-node groups, secure networking).
- **CI/CD:** Jenkins on EC2 orchestrating pipelines integrated with GitHub & Docker Hub.
- **Security:** Gitleaks, Trivy, SonarQube, HashiCorp Vault, RBAC policies.
- **Monitoring:** Prometheus & Grafana with custom dashboards.
- **Artifact Management:** Nexus deployed in Kubernetes.
- **Database:** MongoDB StatefulSet with persistent storage.

---

## 🔑 Roles & Responsibilities
- Provisioned AWS EKS cluster using Terraform with secure networking.
- Deployed Jenkins on EC2 for CI/CD orchestration.
- Installed SonarQube & Nexus inside Kubernetes for code quality & artifact management.
- Configured Prometheus & Grafana for real-time monitoring.
- Designed Jenkins CI pipeline to:
  - Clone repo & run **Gitleaks** scans.
  - Compile .NET app & run **Trivy FS scans**.
  - Execute unit tests & **SonarQube analysis**.
  - Build & tag Docker images, scan with **Trivy**, push to Docker Hub.
  - Update Kubernetes manifests & send email notifications.
- Built CD pipeline to:
  - Deploy manifests to EKS.
  - Verify deployments & trigger email alerts.
- Configured **HashiCorp Vault** for dynamic secret injection.
- Deployed **MongoDB StatefulSet** with persistent storage.
- Enforced **RBAC policies** for Kubernetes security & isolation.

---

## ⚙️ Step-by-Step Implementation.

### 1️⃣ Infrastructure Setup (Terraform + AWS)
**Prerequisites**
- AWS account with programmatic access (Access Key + Secret Key).
- IAM user with permissions: `AmazonEKSFullAccess`, `AmazonEC2FullAccess`, `IAMFullAccess`, `AmazonVPCFullAccess`.
- Installed locally:
  - Terraform (`>=1.5`)
  - AWS CLI
  - kubectl

**Create Terraform Project Structure**
```bash
mkdir terraform-eks
cd terraform-eks
touch main.tf variables.tf outputs.tf provider.tf
```

**Configure AWS Provider (`provider.tf`)**
```hcl
provider "aws" {
  region = "ap-south-1"   # Change to your region
}
```

**Define VPC & Networking (`main.tf`)**
- Custom VPC with subnets, route tables, IGW, NAT.
- Example snippet:

  ```hcl
  resource "aws_vpc" "devsecops_vpc" {
    cidr_block = "10.0.0.0/16"
    tags = { Name = "devsecops-vpc" }
  }

  resource "aws_subnet" "public_subnet" {
    vpc_id            = aws_vpc.devsecops_vpc.id
    cidr_block        = "10.0.1.0/24"
    map_public_ip_on_launch = true
    availability_zone = "ap-south-1a"
    tags = { Name = "public-subnet" }
  }
  ```

**Provision EKS Cluster**
- Use Terraform EKS module:

  ```hcl
  module "eks" {
    source          = "terraform-aws-modules/eks/aws"
    cluster_name    = "devsecops-cluster"
    cluster_version = "1.29"
    subnets         = [aws_subnet.public_subnet.id]
    vpc_id          = aws_vpc.devsecops_vpc.id

    node_groups = {
      devsecops_nodes = {
        desired_capacity = 2
        max_capacity     = 3
        min_capacity     = 1
        instance_types   = ["t3.medium"]
      }
    }
  }
  ```

**Security Groups & IAM Roles**
- Create SGs for Jenkins, EKS, DB.
- Example IAM role for EKS:

  ```hcl
  resource "aws_iam_role" "eks_role" {
    name = "eksClusterRole"
    assume_role_policy = data.aws_iam_policy_document.eks_assume.json
  }
  ```

**Apply Terraform**
```bash
terraform init
terraform plan
terraform apply -auto-approve
```

**Verify Cluster**
```bash
aws eks update-kubeconfig --name devsecops-cluster --region ap-south-1
kubectl get nodes
```
- We should see worker nodes ready.

### 2️⃣ CI/CD Orchestration (Jenkins + GitHub)
**Launch Jenkins on Ubuntu EC2**
- Provision EC2 Instance:
  - Ubuntu 22.04 LTS, t2.medium (or higher).
  - Security group: allow inbound `22` (SSH) and `8080` (Jenkins UI).
- Install Java & Jenkins:

  ```bash
  sudo apt update
  sudo apt install -y openjdk-17-jdk
  curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io.key | sudo tee \
    /usr/share/keyrings/jenkins-keyring.asc > /dev/null
  echo deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] \
    https://pkg.jenkins.io/debian-stable binary/ | sudo tee \
    /etc/apt/sources.list.d/jenkins.list > /dev/null
  sudo apt update
  sudo apt install -y jenkins
  ```
- Install Docker (for builds):
  ```bash
  sudo apt install -y docker.io
  sudo usermod -aG docker jenkins
  sudo systemctl restart jenkins
  ```
- Enable Jenkins service:
  ```bash
  sudo systemctl enable jenkins
  sudo systemctl start jenkins
  ```
- Access Jenkins UI:
  - Open `http://<EC2-Public-IP>:8080`
  - Unlock Jenkins with initial admin password:

    ```bash
    sudo cat /var/lib/jenkins/secrets/initialAdminPassword
    ```

**Configure Jenkins**
- Install plugins:
  - GitHub Integration
  - Pipeline
  - Kubernetes
  - Email Extension
- Create admin user and configure SMTP for email notifications.

**Integrate GitHub**
- Generate GitHub Personal Access Token (PAT).
- Add GitHub credentials in Jenkins (`Manage Jenkins ---> Credentials`).
- Configure Webhook:
  - In GitHub repo ---> Settings ---> Webhooks ---> Add webhook.
  - Payload URL: `http://<EC2-Public-IP>:8080/github-webhook/`
  - Content type: `application/json`
  - Trigger: “Push events”.

**Create Jenkins Pipeline Job**
- New Item ---> Pipeline ---> GitHub project.
- Pipeline script (Jenkinsfile):

  ```groovy
  pipeline {
    agent any
    stages {
      stage('Clone Repo') {
        steps {
          git branch: 'main', url: 'https://github.com/<your-username>/<repo>.git'
        }
      }
      stage('Build') {
        steps {
          sh 'dotnet build'
        }
      }
    }
  }
  ```
- Save and run ---> Jenkins should pull code and build.

**Jenkins can successfully pull code from GitHub and run a basic pipeline job.
At this stage, we’ve laid the foundation for integrating security scans and Docker builds in later steps.**

### 3️⃣ Security Tools in CI Pipeline
**Install SonarQube & Nexus in Kubernetes**
- Add Helm repos:

  ```bash
  helm repo add sonarqube https://SonarSource.github.io/helm-chart-sonarqube
  helm repo add sonatype https://sonatype.github.io/helm3-charts/
  helm repo update
  ```
- Deploy SonarQube:
  ```bash
  helm install sonar sonarqube/sonarqube -n devsecops --create-namespace
  ```
- Deploy Nexus:
  ```bash
  helm install nexus sonatype/nexus-repository-manager -n devsecops
  ```
- Expose services:
  - Use `NodePort` or `Ingress` for external access.
  - Example ingress snippet:

    ```yaml
    apiVersion: networking.k8s.io/v1
    kind: Ingress
    metadata:
      name: sonar-ingress
      namespace: devsecops
    spec:
      rules:
      - host: sonar.example.com
        http:
          paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: sonar-sonarqube
                port:
                  number: 9000
    ```
  - We should be able to access SonarQube and Nexus via browser.

**Jenkins Pipeline Stages (Security Integration)**

Here’s a Jenkinsfile template with all security steps:
```groovy
pipeline {
  agent any

  environment {
    DOCKERHUB_CREDENTIALS = credentials('dockerhub-creds')
    SONARQUBE_SERVER = 'SonarQube'
  }

  stages {
    stage('Clone Repo') {
      steps {
        git branch: 'main', url: 'https://github.com/<your-username>/<repo>.git'
      }
    }

    stage('Secret Scan - Gitleaks') {
      steps {
        sh 'gitleaks detect --source . --report-path gitleaks-report.json'
      }
    }

    stage('Build .NET App') {
      steps {
        sh 'dotnet build'
      }
    }

    stage('Filesystem Scan - Trivy') {
      steps {
        sh 'trivy fs . --exit-code 1 --severity HIGH,CRITICAL'
      }
    }

    stage('Unit Tests & SonarQube Analysis') {
      steps {
        sh 'dotnet test'
        withSonarQubeEnv('SonarQube') {
          sh 'dotnet sonarscanner begin /k:"project-key" /d:sonar.login=$SONARQUBE_TOKEN'
          sh 'dotnet build'
          sh 'dotnet sonarscanner end /d:sonar.login=$SONARQUBE_TOKEN'
        }
      }
    }

    stage('Docker Build & Image Scan') {
      steps {
        sh 'docker build -t <dockerhub-username>/dotnet-app:${BUILD_NUMBER} .'
        sh 'trivy image <dockerhub-username>/dotnet-app:${BUILD_NUMBER} --exit-code 1 --severity HIGH,CRITICAL'
      }
    }

    stage('Push to DockerHub') {
      steps {
        withCredentials([usernamePassword(credentialsId: 'dockerhub-creds', usernameVariable: 'USER', passwordVariable: 'PASS')]) {
          sh 'echo $PASS | docker login -u $USER --password-stdin'
          sh 'docker push <dockerhub-username>/dotnet-app:${BUILD_NUMBER}'
        }
      }
    }

    stage('Update Kubernetes Manifests') {
      steps {
        sh '''
        sed -i "s|image: .*|image: <dockerhub-username>/dotnet-app:${BUILD_NUMBER}|" k8s/app/deployment.yaml
        git add k8s/app/deployment.yaml
        git commit -m "Update image tag to ${BUILD_NUMBER}"
        git push origin main
        '''
      }
    }

    stage('Email Notification') {
      steps {
        emailext(
          subject: "Build #${BUILD_NUMBER} Status",
          body: "Pipeline completed. Check SonarQube, Trivy, and deployment status.",
          to: "team@example.com"
        )
      }
    }
  }
}
```
Jenkins pipeline should **fail automatically** if:
- Secrets are detected by **Gitleaks**.
- Vulnerabilities are found by **Trivy**.
- SonarQube quality gates fail.

This enforces **DevSecOps best practices** by embedding security into CI/CD.

### 4️⃣ CD Pipeline (Deployment to EKS)
**Pipeline Stages**
- Our Jenkins CD pipeline should include:
  - Apply Kubernetes Manifests

    ```groovy
    stage('Deploy to EKS') {
      steps {
        sh 'kubectl apply -f k8s/app/'
      }
    }
    ```
  - Verify Deployment
    ```groovy
    stage('Verify Deployment') {
      steps {
        sh 'kubectl get pods -n default'
        sh 'kubectl rollout status deployment/dotnet-app -n default'
      }
    }
    ```
  - Send Email Alerts
    ```groovy
    stage('Deployment Notification') {
      steps {
        emailext(
          subject: "Deployment Status - Build #${BUILD_NUMBER}",
          body: "Application deployed to EKS. Verify pods and services are running.",
          to: "team@example.com"
        )
      }
    }
    ```
**Full Jenkinsfile (CD Pipeline Example)**
```groovy
pipeline {
  agent any

  stages {
    stage('Deploy to EKS') {
      steps {
        sh 'kubectl apply -f k8s/app/'
      }
    }

    stage('Verify Deployment') {
      steps {
        sh 'kubectl get pods -n default'
        sh 'kubectl rollout status deployment/dotnet-app -n default'
      }
    }

    stage('Deployment Notification') {
      steps {
        emailext(
          subject: "Deployment Status - Build #${BUILD_NUMBER}",
          body: "Application deployed successfully to EKS. Check cluster for pod health.",
          to: "team@example.com"
        )
      }
    }
  }
}
```
After running this pipeline:
- Our application should be live in EKS.
- Jenkins will confirm rollout status.
- Team receives email alerts post‑deployment.

### 5️⃣ Monitoring & Observability
**Deploy Prometheus & Grafana via Helm**
- Add Helm repos:
  ```bash
  helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
  helm repo add grafana https://grafana.github.io/helm-charts
  helm repo update
  ```
- Install Prometheus:
  ```bash
  kubectl create namespace monitoring
  helm install prometheus prometheus-community/kube-prometheus-stack -n monitoring
  ```
- Install Grafana:

  Grafana is included in the kube‑prometheus‑stack, but we can install standalone if needed:
  ```bash
  helm install grafana grafana/grafana -n monitoring
  ```
- Expose Grafana:
  ```bash
  kubectl port-forward svc/grafana 3000:80 -n monitoring
  ```
  - Access at `http://localhost:3000` (default user: `admin`, password: `prom-operator`).

**Configure Prometheus Scrape Targets**
- Prometheus automatically scrapes Kubernetes components.
- To scrape our app:

  Add annotations in our Deployment/Service:
  ```yaml
  metadata:
    annotations:
      prometheus.io/scrape: "true"
      prometheus.io/port: "8080"
  ```

**Create Grafana Dashboards**
- Import dashboards from Grafana marketplace (e.g., Kubernetes cluster monitoring, .NET app metrics).
- Build custom dashboards for:
  - CPU & Memory usage
  - Request latency
  - Pod health & restarts

**Configure Alerts**
- Define alerting rules in Prometheus:

  ```yaml
  groups:
  - name: app-alerts
    rules:
    - alert: HighCPUUsage
      expr: sum(rate(container_cpu_usage_seconds_total[2m])) > 0.8
      for: 2m
      labels:
        severity: warning
      annotations:
        description: "CPU usage > 80% for 2m"
  ```
- Integrate with Email/Slack using Alertmanager:
  - Configure alertmanager.yaml with SMTP or Slack webhook.

**We should now see live metrics and dashboards for both our application and infrastructure.**

**Alerts will notify us proactively if thresholds are breached.**

### 6️⃣ Secret Management (Vault)
**Deploy HashiCorp Vault as StatefulSet**
- Create a manifest `vault-statefulset.yaml`:

  ```yaml
  apiVersion: apps/v1
  kind: StatefulSet
  metadata:
    name: vault
    namespace: security
  spec:
    serviceName: "vault"
    replicas: 1
    selector:
      matchLabels:
        app: vault
    template:
      metadata:
        labels:
          app: vault
      spec:
        containers:
        - name: vault
          image: hashicorp/vault:1.15.0
          ports:
          - containerPort: 8200
          volumeMounts:
          - name: vault-data
            mountPath: /vault/data
    volumeClaimTemplates:
    - metadata:
        name: vault-data
      spec:
        accessModes: ["ReadWriteOnce"]
        resources:
          requests:
            storage: 1Gi
  ```
- Expose Vault with a service:

  ```yaml
  apiVersion: v1
  kind: Service
  metadata:
    name: vault
    namespace: security
  spec:
    ports:
    - port: 8200
      targetPort: 8200
    selector:
      app: vault
  ```

**Enable Kubernetes Auth Method**
- Inside Vault pod:

  ```bash
  vault auth enable kubernetes
  vault write auth/kubernetes/config \
    token_reviewer_jwt="$(cat /var/run/secrets/kubernetes.io/serviceaccount/token)" \
    kubernetes_host="https://$KUBERNETES_PORT_443_TCP_ADDR" \
    kubernetes_ca_cert=@/var/run/secrets/kubernetes.io/serviceaccount/ca.crt
  ```

**Configure Policies for Workloads**
- Create a policy `db-policy.hcl`:

  ```hcl
  path "secret/data/db/*" {
    capabilities = ["read"]
  }
  ```
- Apply policy:
  ```bash
  vault policy write db-policy db-policy.hcl
  ```
- Bind policy to a Kubernetes service account:
  ```bash
  vault write auth/kubernetes/role/db-role \
    bound_service_account_names=db-app \
    bound_service_account_namespaces=default \
    policies=db-policy \
    ttl=1h
  ```

**Inject Secrets Dynamically into Pods**
- Example pod manifest with Vault Agent injector:

  ```yaml
  apiVersion: v1
  kind: Pod
  metadata:
    name: db-client
    namespace: default
    annotations:
      vault.hashicorp.com/agent-inject: "true"
      vault.hashicorp.com/role: "db-role"
      vault.hashicorp.com/agent-inject-secret-db-creds.txt: "secret/data/db/creds"
  spec:
    serviceAccountName: db-app
    containers:
    - name: app
      image: alpine
      command: ["cat", "/vault/secrets/db-creds.txt"]
  ```

**Test**
- Deploy the pod.
- Check logs: it should print DB credentials injected from Vault.
- No secrets are hardcoded in manifests.

**Secrets are injected securely into workloads using Vault.**

**Pods retrieve credentials dynamically, ensuring no hardcoded secrets in code or manifests.**

### 7️⃣ Database Layer (MongoDB StatefulSet)
**Deploy MongoDB StatefulSet**
- Create a manifest `mongodb-statefulset.yaml`:

  ```yaml
  apiVersion: apps/v1
  kind: StatefulSet
  metadata:
    name: mongodb
    namespace: database
  spec:
    serviceName: "mongodb"
    replicas: 1
    selector:
      matchLabels:
        app: mongodb
    template:
      metadata:
        labels:
          app: mongodb
      spec:
        containers:
        - name: mongodb
          image: mongo:6.0
          ports:
          - containerPort: 27017
          volumeMounts:
          - name: mongo-persistent-storage
            mountPath: /data/db
    volumeClaimTemplates:
    - metadata:
        name: mongo-persistent-storage
      spec:
        accessModes: ["ReadWriteOnce"]
        resources:
          requests:
            storage: 5Gi
  ```

**Expose MongoDB Service**
- Create `mongodb-service.yaml`:

  ```yaml
  apiVersion: v1
  kind: Service
  metadata:
    name: mongodb
    namespace: database
  spec:
    ports:
    - port: 27017
      targetPort: 27017
    clusterIP: None   # Headless service for StatefulSet
    selector:
      app: mongodb
  ```
  - This ensures MongoDB is accessible internally to our application pods.

**Connect Application to MongoDB**
- Update our application’s configuration (e.g., in `appsettings.json` for .NET):

  ```json
  {
    "ConnectionStrings": {
      "MongoDb": "mongodb://mongodb.database.svc.cluster.local:27017/mydb"
    }
  }
  ```
  - `mongodb.database.svc.cluster.local` ---> internal DNS name of the MongoDB service.
  - `mydb` ---> database name.

**Test Connectivity**
- Deploy your .NET app with updated config.
- Check logs to confirm connection established.
- Run CRUD operations to verify read/write.

**Application can read/write data to MongoDB inside EKS.**

**Data persists across pod restarts thanks to PVCs.**

### 8️⃣ Governance & Security (RBAC + Network Policies)
**RBAC Policies**
- Create roles for each component (Jenkins, monitoring, app, DB):

  Example: Jenkins Role & RoleBinding

  ```yaml
  apiVersion: rbac.authorization.k8s.io/v1
  kind: Role
  metadata:
    namespace: ci-cd
    name: jenkins-role
  rules:
  - apiGroups: [""]
    resources: ["pods", "services", "configmaps"]
    verbs: ["get", "list", "watch", "create", "update", "delete"]

  ---
  apiVersion: rbac.authorization.k8s.io/v1
  kind: RoleBinding
  metadata:
    name: jenkins-rolebinding
    namespace: ci-cd
  subjects:
  - kind: ServiceAccount
    name: jenkins
    namespace: ci-cd
  roleRef:
    kind: Role
    name: jenkins-role
    apiGroup: rbac.authorization.k8s.io
  ```

- Monitoring Role (Prometheus/Grafana)

  ```yaml
  apiVersion: rbac.authorization.k8s.io/v1
  kind: ClusterRole
  metadata:
    name: monitoring-role
  rules:
  - apiGroups: [""]
    resources: ["nodes", "pods", "services", "endpoints"]
    verbs: ["get", "list", "watch"]
  ```

- App Role (Namespace‑restricted)

  ```yaml
  apiVersion: rbac.authorization.k8s.io/v1
  kind: Role
  metadata:
    namespace: app
    name: app-role
  rules:
  - apiGroups: [""]
    resources: ["pods", "services"]
    verbs: ["get", "list"]
  ```

- DB Role (Namespace‑restricted)

  ```yaml
  apiVersion: rbac.authorization.k8s.io/v1
  kind: Role
  metadata:
    namespace: database
    name: db-role
  rules:
  - apiGroups: [""]
    resources: ["pods", "persistentvolumeclaims"]
    verbs: ["get", "list", "create"]
  ```

**Restrict Namespace Access**
- Create separate namespaces: `ci-cd`, `monitoring`, `app`, `database`.
- Assign roles only within their namespace.
- Prevent cross‑namespace access unless explicitly required.

**Network Policies for Pod Isolation**

  Example: Allow only app pods to talk to DB service.

  ```yaml
  apiVersion: networking.k8s.io/v1
  kind: NetworkPolicy
  metadata:
    name: allow-app-to-db
    namespace: database
  spec:
    podSelector:
      matchLabels:
        app: mongodb
    ingress:
    - from:
      - namespaceSelector:
          matchLabels:
            name: app
      ports:
      - protocol: TCP
        port: 27017
  ```
  - This ensures only pods in the app namespace can connect to MongoDB.

**Pod Security & Compliance**
- PodSecurityPolicies (deprecated in newer versions) ---> use OPA/Gatekeeper or Kyverno.

  Example Gatekeeper constraint: enforce non‑root containers.

  ```yaml
  apiVersion: constraints.gatekeeper.sh/v1beta1
  kind: K8sPSPNoRootUser
  metadata:
    name: no-root-user
  spec:
    match:
      kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
  ```

**Each component (Jenkins, monitoring, app, DB) is isolated in its own namespace.**

**RBAC enforces least privilege.**

**Network policies restrict communication paths.**

**Pod security policies/OPA ensure compliance.**