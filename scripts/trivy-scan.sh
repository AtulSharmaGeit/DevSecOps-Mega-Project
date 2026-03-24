#!/bin/bash
set -e

TARGET=$1

if [ -z "$TARGET" ]; then
  echo "Usage: ./trivy-scan.sh <path-or-image>"
  exit 1
fi

echo "🛡 Running Trivy scan on $TARGET..."
trivy $TARGET --exit-code 1 --severity HIGH,CRITICAL

if [ $? -ne 0 ]; then
  echo "❌ Vulnerabilities found in $TARGET!"
  exit 1
else
  echo "✅ No critical vulnerabilities."
fi
