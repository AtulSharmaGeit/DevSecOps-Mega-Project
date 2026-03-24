#!/bin/bash
set -e

STATUS=$1
EMAIL="team@example.com"

if [ -z "$STATUS" ]; then
  STATUS="Unknown"
fi

echo "📧 Sending notification: Build Status = $STATUS"

# Example using mailx (ensure SMTP configured)
echo "Pipeline completed with status: $STATUS" | mail -s "Pipeline Status" $EMAIL
