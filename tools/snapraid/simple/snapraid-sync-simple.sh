#!/usr/bin/env bash
########################################################################
#                                                                      #
#   Simplified SnapRAID Sync Script with n8n Notifications            #
#                                                                      #
########################################################################

######################
#  SCRIPT VARIABLES  #
######################

# Get the current directory
CURRENT_DIR=$(dirname "${0}")

# Load configuration
CONFIG_FILE="$CURRENT_DIR/simple.sh"
if [ ! -f "$CONFIG_FILE" ]; then
  echo "Configuration file not found: $CONFIG_FILE"
  exit 1
fi
source "$CONFIG_FILE"

# Internal variables (not user-configurable)
SNAPRAID_BIN="$(command -v snapraid)"
TMP_OUTPUT="/tmp/snapraid-sync-simple.out"
SYNC_MARKER="SYNC -"
EMAIL_SUBJECT_PREFIX="(SnapRAID on $(hostname))"

####################
#   FUNCTIONS      #
####################

function check_root() {
  if [ "$(id -u)" -ne 0 ]; then
    echo "This script must be run as root. Exiting."
    exit 1
  fi
}

function check_snapraid_binary() {
  if [ -z "$SNAPRAID_BIN" ]; then
    echo "ERROR: SnapRAID binary not found in PATH."
    echo "Please check if SnapRAID is installed correctly."
    exit 1
  fi
}

function check_snapraid_config() {
  if [ ! -f "$SNAPRAID_CONF" ]; then
    echo "ERROR: SnapRAID configuration file not found: $SNAPRAID_CONF"
    echo "Please update SNAPRAID_CONF in simple.sh."
    exit 1
  fi
}

function check_n8n_script() {
  if [ ! -x "$N8N_NOTIFICATION" ]; then
    echo "WARNING: n8n notification script not found or not executable: $N8N_NOTIFICATION"
    echo "Notifications will be skipped."
    return 1
  fi
  return 0
}

function check_snapraid_running() {
  if pgrep -x snapraid >/dev/null; then
    echo "ERROR: SnapRAID is already running."
    echo "Please check the status of the previous SnapRAID job before running this script again."
    exit 1
  fi
}

function parse_sync_output() {
  # Check if sync completed successfully by looking for markers
  if grep -qw "$SYNC_MARKER Everything OK" "$TMP_OUTPUT" || \
     grep -qw "$SYNC_MARKER Nothing to do" "$TMP_OUTPUT"; then
    echo "SUCCESS"
    return 0
  elif grep -q "Everything OK" "$TMP_OUTPUT" || \
       grep -q "Nothing to do" "$TMP_OUTPUT"; then
    echo "SUCCESS"
    return 0
  else
    echo "FAILED"
    return 1
  fi
}

function extract_statistics() {
  # Extract file statistics from the sync output
  local added=$(grep -oP 'saved,\s+\K\d+(?=\s+added)' "$TMP_OUTPUT" | tail -1)
  local removed=$(grep -oP '\d+(?=\s+removed)' "$TMP_OUTPUT" | tail -1)
  local updated=$(grep -oP '\d+(?=\s+updated)' "$TMP_OUTPUT" | tail -1)
  local moved=$(grep -oP '\d+(?=\s+moved)' "$TMP_OUTPUT" | tail -1)
  local copied=$(grep -oP '\d+(?=\s+copied)' "$TMP_OUTPUT" | tail -1)

  # Default to 0 if not found
  added=${added:-0}
  removed=${removed:-0}
  updated=${updated:-0}
  moved=${moved:-0}
  copied=${copied:-0}

  echo "Added: $added | Removed: $removed | Updated: $updated | Moved: $moved | Copied: $copied"
}

function send_notification() {
  local subject="$1"
  local message="$2"

  if check_n8n_script; then
    echo "Sending notification via n8n..."
    if "$N8N_NOTIFICATION" "$subject" "$message"; then
      echo "Notification sent successfully."
    else
      echo "Failed to send notification."
    fi
  fi
}

####################
#   MAIN SCRIPT    #
####################

function main() {
  echo "========================================="
  echo "SnapRAID Sync - Simplified Script"
  echo "Started: $(date)"
  echo "========================================="

  # Perform checks
  check_root
  check_snapraid_binary
  check_snapraid_config
  check_snapraid_running

  echo ""
  echo "Configuration:"
  echo "  SnapRAID Binary: $SNAPRAID_BIN"
  echo "  SnapRAID Config: $SNAPRAID_CONF"
  echo "  Output File: $TMP_OUTPUT"
  echo ""

  # Clear temporary output file
  true > "$TMP_OUTPUT"

  # Run SnapRAID sync
  echo "========================================="
  echo "Running SnapRAID SYNC..."
  echo "========================================="

  START_TIME=$(date +%s)

  # Run sync and capture output
  if $SNAPRAID_BIN -c "$SNAPRAID_CONF" -q sync 2>&1 | tee "$TMP_OUTPUT"; then
    SYNC_EXIT_CODE=0
  else
    SYNC_EXIT_CODE=$?
  fi

  END_TIME=$(date +%s)
  ELAPSED=$((END_TIME - START_TIME))
  ELAPSED_MIN=$((ELAPSED / 60))
  ELAPSED_SEC=$((ELAPSED % 60))

  # Insert marker for parsing
  sed -i "s/^Everything OK/${SYNC_MARKER} Everything OK/g; s/^Nothing to do/${SYNC_MARKER} Nothing to do/g" "$TMP_OUTPUT"

  echo ""
  echo "========================================="
  echo "SYNC completed in ${ELAPSED_MIN}m ${ELAPSED_SEC}s"
  echo "========================================="
  echo ""

  # Parse the output
  SYNC_STATUS=$(parse_sync_output)
  STATISTICS=$(extract_statistics)

  echo "Status: $SYNC_STATUS"
  echo "Statistics: $STATISTICS"
  echo ""

  # Prepare notification
  if [ "$SYNC_STATUS" = "SUCCESS" ]; then
    SUBJECT="[COMPLETED] SnapRAID SYNC Job $EMAIL_SUBJECT_PREFIX"
    MESSAGE="SnapRAID SYNC completed successfully

Time: ${ELAPSED_MIN}m ${ELAPSED_SEC}s
$STATISTICS

Check the full log at: $TMP_OUTPUT"
  else
    SUBJECT="[FAILED] SnapRAID SYNC Job $EMAIL_SUBJECT_PREFIX"
    MESSAGE="SnapRAID SYNC job failed or did not complete successfully

Exit Code: $SYNC_EXIT_CODE
Time: ${ELAPSED_MIN}m ${ELAPSED_SEC}s

Please check the full log at: $TMP_OUTPUT"
  fi

  # Send notification
  send_notification "$SUBJECT" "$MESSAGE"

  echo "========================================="
  echo "Script completed: $(date)"
  echo "========================================="

  # Exit with appropriate code
  if [ "$SYNC_STATUS" = "SUCCESS" ]; then
    exit 0
  else
    exit 1
  fi
}

# Run main function
main "$@"
