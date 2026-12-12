# Configuration for snapraid-sync-simple.sh
# A minimal config — only the settings relevant to the simple sync script.

# SnapRAID configuration file location.
SNAPRAID_CONF="/etc/snapraid.conf"

# Path to the n8n notification script.
# $CURRENT_DIR resolves to the directory where snapraid-sync-simple.sh lives.
N8N_NOTIFICATION="$CURRENT_DIR/n8n-notification.sh"
