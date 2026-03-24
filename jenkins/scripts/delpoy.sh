#!/bin/bash
set -e
echo "🐳 Building & pushing Docker image..."
IMAGE="<dockerhub-username>/dotnet-app:${BUILD_NUMBER}"

docker build -t $IMAGE .
trivy image $IMAGE --exit-code 1 --severity HIGH,CRITICAL

echo "📦 Pushing image to DockerHub..."
echo $DOCKERHUB_PASS | docker login -u $DOCKERHUB_USER --password-stdin
docker push $IMAGE

# Update Kubernetes manifest
sed -i "s|image: .*|image: $IMAGE|" k8s/app/deployment.yaml
git add k8s/app/deployment.yaml
git commit -m "Update image tag to ${BUILD_NUMBER}"
git push origin main
