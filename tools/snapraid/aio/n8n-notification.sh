#!/bin/bash
# Sends a snapraid-aio-script report to the n8n "SnapRAID Summarizer" webhook.
# The AIO script calls it as its HOOK_NOTIFICATION:
#   ./n8n-notification.sh <subject> <message>
#   ./n8n-notification.sh <subject> --file <file>
# The webhook URL and basic-auth login come from an env file, never from this script:
#   N8N_SNAPRAID_ENV (default /etc/snapraid-n8n.env), see n8n.env.example.

ENV_FILE="${N8N_SNAPRAID_ENV:-/etc/snapraid-n8n.env}"
if [ ! -r "$ENV_FILE" ]; then
    echo "n8n-notification: cannot read $ENV_FILE" >&2
    exit 1
fi
# shellcheck source=/dev/null
. "$ENV_FILE"
: "${WEBHOOK_URL:?WEBHOOK_URL is not set in $ENV_FILE}"
: "${AUTH_USER:?AUTH_USER is not set in $ENV_FILE}"
: "${AUTH_PASS:?AUTH_PASS is not set in $ENV_FILE}"

if [ "$#" -eq 2 ]; then
    DATA=(--data "$2")
elif [ "$#" -eq 3 ] && [ "$2" == "--file" ]; then
    if [ ! -f "$3" ]; then
        echo "File not found: $3"
        exit 2
    fi
    DATA=(--data-binary @"$3")
else
    echo "Usage:"
    echo "  $0 <subject> <message>"
    echo "  $0 <subject> --file <file>"
    exit 1
fi

# The login goes to curl on stdin, so it never shows in the process list.
if ! printf 'user = "%s:%s"\n' "$AUTH_USER" "$AUTH_PASS" | curl --config - -X POST "$WEBHOOK_URL" \
    -H "Content-Type: text/plain" "${DATA[@]}" --silent --show-error --fail; then
    echo "Failed to send notification to n8n."
    exit 1
fi
echo "Notification sent successfully to n8n."
