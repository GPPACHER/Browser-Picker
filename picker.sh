#!/bin/bash
#
# BrowserPicker picker script
# Presents a native choose-from-list dialog showing the requested URL,
# the originating application, and any detected redirect chain.
# Logs every request and outcome to ~/Library/Logs/BrowserPicker.log.

URL="${1:-}"
SOURCE_NAME="${2:-unknown}"
SOURCE_BUNDLE="${3:-unknown}"

LOG_DIR="${HOME}/Library/Logs"
LOG_FILE="${LOG_DIR}/BrowserPicker.log"
mkdir -p "${LOG_DIR}"

TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

# Try to detect server-side redirects without downloading the body.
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

# Log the incoming request (and any detected redirect chain).
{
    echo -n "[${TIMESTAMP}] REQUEST url=\"${URL}\" source_name=\"${SOURCE_NAME}\" source_bundle=\"${SOURCE_BUNDLE}\""
    if [ -n "${REDIRECT_INFO}" ]; then
        echo -n " redirects=\"${REDIRECT_INFO}\""
    fi
    echo
} >> "${LOG_FILE}"

# Build the dialog prompt. AppleScript prompts cannot contain literal newlines,
# so use pipe separators.
PROMPT="From: ${SOURCE_NAME}"
if [ -n "${URL}" ]; then
    PROMPT="${PROMPT} | URL: ${URL}"
fi
if [ -n "${REDIRECT_INFO}" ]; then
    PROMPT="${PROMPT} | Redirects: ${REDIRECT_INFO}"
fi

# Show the native picker dialog.
CHOICE=$(osascript <<EOF
set browserList to {"Safari", "Firefox", "Zen", "Mullvad Browser", "➡️ Save to Obsidian", "Other App..."}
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

# Helper to open a URL in an app, or just the app when no URL.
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
    "➡️ Save to Obsidian")
        # Save URL to Obsidian redirects.md
        VAULT_PATH="${HOME}/powerupmyAI"
        REDIRECTS_FILE="${VAULT_PATH}/02-Areas/redirects.md"
        TIMESTAMP_OBS=$(date '+%Y-%m-%d %H:%M:%S')
        echo "- [${TIMESTAMP_OBS}] ${URL}" >> "${REDIRECTS_FILE}"
        echo "[${TIMESTAMP}] REDIRECT_OBSIDIAN url=\"${URL}\" source_name=\"${SOURCE_NAME}\" saved_to=\"${REDIRECTS_FILE}\"" >> "${LOG_FILE}"
        # Optionally open Obsidian
        open -a "Obsidian" "obsidian://open?vault=powerupmyAI&file=02-Areas/redirects"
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
