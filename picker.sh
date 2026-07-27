#!/bin/bash
#
# BrowserPicker picker script
# Presents a native choose-from-list dialog showing the requested URL,
# the originating application, and any detected redirect chain.
# Automatically saves URLs to Obsidian redirects.md (last 20 entries).
# Logs every request and outcome to ~/Library/Logs/BrowserPicker.log.

URL="${1:-}"
SOURCE_NAME="${2:-unknown}"
SOURCE_BUNDLE="${3:-unknown}"

LOG_DIR="${HOME}/Library/Logs"
LOG_FILE="${LOG_DIR}/BrowserPicker.log"
mkdir -p "${LOG_DIR}"

TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

# ============================================================================
# AUTO-SAVE TO OBSIDIAN (like clipboard-to-obsidian.sh)
# ============================================================================
if [ -n "${URL}" ]; then
    VAULT_PATH="${HOME}/powerupmyAI"
    REDIRECTS_FILE="${VAULT_PATH}/02-Areas/redirects-last10.md"
    MAX_ENTRIES=20
    
    # Ensure directory exists
    mkdir -p "$(dirname "$REDIRECTS_FILE")"
    
    # Append entry with timestamp
    echo "- [${TIMESTAMP}] ${URL}" >> "$REDIRECTS_FILE"
    
    # Keep only last MAX_ENTRIES entries (each entry is ~1 line)
    if [ -f "$REDIRECTS_FILE" ]; then
        tail -n "$MAX_ENTRIES" "$REDIRECTS_FILE" > "$REDIRECTS_FILE.tmp" && mv "$REDIRECTS_FILE.tmp" "$REDIRECTS_FILE"
    fi
    
    # Add header if missing
    if ! grep -q "# Redirects History" "$REDIRECTS_FILE" 2>/dev/null; then
        { echo "# Redirects History"; echo ""; echo "Last 20 URLs from Browser Picker"; echo ""; cat "$REDIRECTS_FILE"; } > "$REDIRECTS_FILE.tmp" && mv "$REDIRECTS_FILE.tmp" "$REDIRECTS_FILE"
    fi
    
    # Log the save
    echo "[${TIMESTAMP}] AUTO_SAVED_OBSIDIAN url=\"${URL}\" source_name=\"${SOURCE_NAME}\" file=\"${REDIRECTS_FILE}\"" >> "${LOG_FILE}"
fi

# ============================================================================
# DETECT REDIRECTS
# ============================================================================
REDIRECT_INFO=""
if [ -n "${URL}" ]; then
    REDIRECT_CHAIN=$(curl --silent --show-error --location --head \
        --max-time 2 \
        --max-redirs 5 \
        --user-agent "BrowserPicker/2.0 (redirect-check)" \
        "${URL}" 2>/dev/null | \
        awk 'BEGIN{IGNORECASE=1} /^Location:/{sub(/^Location:[ \t]*/, ""); print}' | \
        sed 's/[[:space:]]*$//' | \
        head -5)
    if [ -n "${REDIRECT_CHAIN}" ]; then
        REDIRECT_INFO=$(echo "${REDIRECT_CHAIN}" | tr '\n' ' ' | sed 's/  */ /g')
    fi
fi

# Log the incoming request
{
    echo -n "[${TIMESTAMP}] REQUEST url=\"${URL}\" source_name=\"${SOURCE_NAME}\" source_bundle=\"${SOURCE_BUNDLE}\""
    if [ -n "${REDIRECT_INFO}" ]; then
        echo -n " redirects=\"${REDIRECT_INFO}\""
    fi
    echo
} >> "${LOG_FILE}"

# ============================================================================
# SHOW DIALOG (browser options only)
# ============================================================================
PROMPT="From: ${SOURCE_NAME}"
if [ -n "${URL}" ]; then
    PROMPT="${PROMPT} | URL: ${URL}"
fi
if [ -n "${REDIRECT_INFO}" ]; then
    PROMPT="${PROMPT} | Redirects: ${REDIRECT_INFO}"
fi

CHOICE=$(osascript <<EOF
set browserList to {"Safari", "Firefox", "Zen", "Mullvad Browser", "Other App..."}
set chosen to choose from list browserList ¬
    with title "Browser Picker" ¬
    with prompt "${PROMPT}" ¬
    default items {"Safari"} ¬
    cancel button name "Cancel" ¬
    OK button name "Open"
if chosen is false then
    return ""
else
    return item 1 of chosen as string
end if
EOF
)

if [ -z "${CHOICE}" ]; then
    echo "[${TIMESTAMP}] CANCELLED url=\"${URL}\" source_name=\"${SOURCE_NAME}\"" >> "${LOG_FILE}"
    exit 0
fi

# ============================================================================
# OPEN IN SELECTED BROWSER
# ============================================================================
open_in_app() {
    local app_name="$1"
    local target_url="$2"
    if [ -n "${target_url}" ]; then
        open -a "${app_name}" "${target_url}"
    else
        open -a "${app_name}"
    fi
}

case "${CHOICE}" in
    "Safari")
        open -b "com.apple.Safari" "${URL}" 2>/dev/null || open_in_app "Safari" "${URL}"
        echo "[${TIMESTAMP}] OPENED browser=\"Safari\" url=\"${URL}\" source_name=\"${SOURCE_NAME}\"" >> "${LOG_FILE}"
        ;;
    "Firefox")
        open -b "org.mozilla.firefox" "${URL}" 2>/dev/null || open_in_app "Firefox" "${URL}"
        echo "[${TIMESTAMP}] OPENED browser=\"Firefox\" url=\"${URL}\" source_name=\"${SOURCE_NAME}\"" >> "${LOG_FILE}"
        ;;
    "Zen")
        open -b "app.zen-browser.zen" "${URL}" 2>/dev/null || open_in_app "Zen" "${URL}"
        echo "[${TIMESTAMP}] OPENED browser=\"Zen\" url=\"${URL}\" source_name=\"${SOURCE_NAME}\"" >> "${LOG_FILE}"
        ;;
    "Mullvad Browser")
        open_in_app "Mullvad Browser" "${URL}"
        echo "[${TIMESTAMP}] OPENED browser=\"Mullvad Browser\" url=\"${URL}\" source_name=\"${SOURCE_NAME}\"" >> "${LOG_FILE}"
        ;;
    "Other App...")
        SELECTED_APP=$(osascript <<'APPLESCRIPT'
try
    set chosenApp to choose application with prompt "Choose an application to open this link:"
    return name of chosenApp as string
on error
    return ""
end try
APPLESCRIPT
)
        if [ -n "${SELECTED_APP}" ]; then
            open_in_app "${SELECTED_APP}" "${URL}"
            echo "[${TIMESTAMP}] OPENED app=\"${SELECTED_APP}\" url=\"${URL}\" source_name=\"${SOURCE_NAME}\"" >> "${LOG_FILE}"
        else
            echo "[${TIMESTAMP}] CANCELLED_APP_SELECTION url=\"${URL}\" source_name=\"${SOURCE_NAME}\"" >> "${LOG_FILE}"
        fi
        ;;
    *)
        echo "[${TIMESTAMP}] UNKNOWN_CHOICE choice=\"${CHOICE}\" url=\"${URL}\" source_name=\"${SOURCE_NAME}\"" >> "${LOG_FILE}"
        ;;
esac
