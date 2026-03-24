#!/bin/bash
set -e

echo "🔍 Running Gitleaks secret scan..."
gitleaks detect --source . --report-path gitleaks-report.json

if [ $? -ne 0 ]; then
  echo "❌ Secrets detected by Gitleaks!"
  exit 1
else
  echo "✅ No secrets found."
fi
