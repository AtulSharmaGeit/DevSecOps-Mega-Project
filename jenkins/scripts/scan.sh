#!/bin/bash
set -e
echo "🔍 Running Gitleaks & Trivy scans..."
gitleaks detect --source . --report-path gitleaks-report.json
trivy fs . --exit-code 1 --severity HIGH,CRITICAL
