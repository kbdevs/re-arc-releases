#!/bin/sh
set -eu

# ReArcReal macOS installer (zero Apple Developer signing / zero Gatekeeper warning).
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/kbdevs/re-arc-releases/main/install.sh | sh

REPO="kbdevs/re-arc-releases"
DEFAULT_FEED_URL="https://github.com/${REPO}/releases/latest/download/latest.json"
FEED_URL="${REARC_UPDATE_FEED_URL:-$DEFAULT_FEED_URL}"
ALLOW_LOCALHOST="${REARC_INSTALL_ALLOW_LOCALHOST:-0}"
EXPECTED_BUNDLE_ID="dev.kbdevs.rearc.real"

log() {
    printf '[rearc-install] %s\n' "$*"
}

fail() {
    printf '[rearc-install] ERROR: %s\n' "$*" >&2
    exit 1
}

is_loopback_http_url() {
    case "$1" in
        http://127.0.0.1:*|http://localhost:*|https://127.0.0.1:*|https://localhost:*)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

validate_no_whitespace() {
    case "$1" in
        ""|*[[:space:]]*)
            return 1
            ;;
        *)
            return 0
            ;;
    esac
}

if [ "$(uname -s)" != "Darwin" ]; then
    fail "ReArcReal is only supported on macOS."
fi

ARCH="$(uname -m)"
if [ "$ARCH" != "arm64" ]; then
    fail "ReArcReal currently requires Apple Silicon (arm64); detected $ARCH."
fi

validate_no_whitespace "$FEED_URL" || fail "Invalid feed URL."
if [ "$ALLOW_LOCALHOST" = "1" ] && is_loopback_http_url "$FEED_URL"; then
    CURL_PROTO_ARGS="--proto =http,https --proto-redir =http,https"
else
    case "$FEED_URL" in
        "https://github.com/${REPO}/"*)
            ;;
        *)
            fail "Untrusted feed URL: $FEED_URL"
            ;;
    esac
    CURL_PROTO_ARGS="--proto =https --proto-redir =https --tlsv1.2"
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/rearc-install.XXXXXX")"
chmod 700 "$TMP_DIR"
MOUNT_POINT="$TMP_DIR/mnt"
STAGED_APP=""
BACKUP_APP=""
MOUNTED="0"

cleanup() {
    if [ "$MOUNTED" = "1" ] && [ -d "$MOUNT_POINT" ]; then
        /usr/bin/hdiutil detach -quiet "$MOUNT_POINT" 2>/dev/null \
            || /usr/bin/hdiutil detach -force -quiet "$MOUNT_POINT" 2>/dev/null \
            || true
    fi
    if [ -n "$STAGED_APP" ] && [ -e "$STAGED_APP" ]; then
        rm -rf "$STAGED_APP" 2>/dev/null || true
    fi
    if [ -n "$TMP_DIR" ] && [ -d "$TMP_DIR" ]; then
        rm -rf "$TMP_DIR" 2>/dev/null || true
    fi
}
trap cleanup EXIT INT TERM

MANIFEST_PATH="$TMP_DIR/latest.json"
log "Checking latest release metadata..."
# shellcheck disable=SC2086
if ! /usr/bin/curl -fsSL $CURL_PROTO_ARGS --connect-timeout 15 --max-time 60 "$FEED_URL" -o "$MANIFEST_PATH"; then
    fail "Could not fetch release metadata from $FEED_URL (no release published yet or network error)."
fi

VERSION="$(/usr/bin/plutil -extract version raw -o - "$MANIFEST_PATH" 2>/dev/null || true)"
BUILD="$(/usr/bin/plutil -extract build raw -o - "$MANIFEST_PATH" 2>/dev/null || true)"
DMG_URL="$(/usr/bin/plutil -extract dmgUrl raw -o - "$MANIFEST_PATH" 2>/dev/null || true)"
EXPECTED_SHA="$(/usr/bin/plutil -extract sha256 raw -o - "$MANIFEST_PATH" 2>/dev/null | tr 'A-F' 'a-f' || true)"

[ -n "$VERSION" ] || fail "Manifest missing 'version'."
case "$BUILD" in
    ""|*[!0-9]*)
        fail "Manifest has invalid numeric 'build': $BUILD"
        ;;
esac
validate_no_whitespace "$DMG_URL" || fail "Manifest has invalid 'dmgUrl'."

if [ "$ALLOW_LOCALHOST" = "1" ] && is_loopback_http_url "$DMG_URL"; then
    :
else
    case "$DMG_URL" in
        "https://github.com/${REPO}/releases/download/"*)
            ;;
        *)
            fail "Manifest dmgUrl is not from https://github.com/${REPO}/releases/download/: $DMG_URL"
            ;;
    esac
fi

if ! printf '%s\n' "$EXPECTED_SHA" | /usr/bin/grep -Eq '^[0-9a-f]{64}$'; then
    fail "Manifest has invalid sha256."
fi

DMG_PATH="$TMP_DIR/ReArcReal.dmg"
log "Downloading ReArcReal $VERSION (build $BUILD)..."
# shellcheck disable=SC2086
/usr/bin/curl -fL --progress-bar $CURL_PROTO_ARGS --connect-timeout 20 --max-time 900 "$DMG_URL" -o "$DMG_PATH"

log "Verifying SHA-256 checksum..."
ACTUAL_SHA="$(/usr/bin/shasum -a 256 "$DMG_PATH" | /usr/bin/awk '{print $1}' | tr 'A-F' 'a-f')"
if [ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]; then
    fail "SHA-256 mismatch! Expected $EXPECTED_SHA, got $ACTUAL_SHA."
fi

log "Mounting and verifying disk image..."
mkdir -p "$MOUNT_POINT"
if ! /usr/bin/hdiutil attach -nobrowse -readonly -mountpoint "$MOUNT_POINT" "$DMG_PATH" >"$TMP_DIR/hdiutil.out" 2>"$TMP_DIR/hdiutil.err"; then
    cat "$TMP_DIR/hdiutil.err" >&2 || true
    fail "Failed to mount disk image."
fi
MOUNTED="1"

SRC_APP="$MOUNT_POINT/ReArcReal.app"
if [ ! -d "$SRC_APP" ] || [ -L "$SRC_APP" ]; then
    fail "ReArcReal.app not found as a valid bundle inside the disk image."
fi

BUNDLE_ID="$(/usr/bin/plutil -extract CFBundleIdentifier raw -o - "$SRC_APP/Contents/Info.plist" 2>/dev/null || true)"
if [ "$BUNDLE_ID" != "$EXPECTED_BUNDLE_ID" ]; then
    fail "Unexpected bundle identifier '$BUNDLE_ID' (expected '$EXPECTED_BUNDLE_ID')."
fi

APP_BUILD="$(/usr/bin/plutil -extract ReArcReleaseBuild raw -o - "$SRC_APP/Contents/Info.plist" 2>/dev/null || true)"
if [ -n "$APP_BUILD" ]; then
    case "$APP_BUILD" in
        *[!0-9]*)
            fail "Invalid ReArcReleaseBuild inside app bundle: $APP_BUILD"
            ;;
    esac
    if [ "$APP_BUILD" -lt "$BUILD" ]; then
        fail "App bundle build ($APP_BUILD) is older than manifest build ($BUILD)."
    fi
fi

/usr/bin/codesign --verify --deep --strict "$SRC_APP" >/dev/null 2>&1 \
    || fail "App bundle signature verification failed."

if [ -n "${REARC_INSTALL_DIR:-}" ]; then
    INSTALL_DIR="$REARC_INSTALL_DIR"
    mkdir -p "$INSTALL_DIR"
elif [ -w "/Applications" ]; then
    INSTALL_DIR="/Applications"
else
    INSTALL_DIR="$HOME/Applications"
    mkdir -p "$INSTALL_DIR"
    log "/Applications is not writable; installing into $INSTALL_DIR instead."
fi

[ -w "$INSTALL_DIR" ] || fail "Install directory $INSTALL_DIR is not writable."

TARGET_APP="$INSTALL_DIR/ReArcReal.app"
STAGED_APP="$INSTALL_DIR/.ReArcReal.app.new.$$"
BACKUP_APP="$INSTALL_DIR/.ReArcReal.app.old.$$"

if /usr/bin/pgrep -f "$TARGET_APP/Contents/MacOS/ReArcReal" >/dev/null 2>&1; then
    log "Quitting running ReArcReal..."
    /usr/bin/osascript -e 'tell application id "dev.kbdevs.rearc.real" to quit' >/dev/null 2>&1 || true
    WAITED=0
    while /usr/bin/pgrep -f "$TARGET_APP/Contents/MacOS/ReArcReal" >/dev/null 2>&1; do
        if [ "$WAITED" -ge 16 ]; then
            fail "ReArcReal is still running. Please quit ReArcReal and re-run this installer."
        fi
        sleep 0.5
        WAITED=$((WAITED + 1))
    done
fi

log "Installing to $TARGET_APP..."
rm -rf "$STAGED_APP" "$BACKUP_APP"
/usr/bin/ditto "$SRC_APP" "$STAGED_APP"
/usr/bin/xattr -dr com.apple.quarantine "$STAGED_APP" 2>/dev/null || true

if [ -e "$TARGET_APP" ]; then
    mv "$TARGET_APP" "$BACKUP_APP"
fi

if ! mv "$STAGED_APP" "$TARGET_APP"; then
    if [ -e "$BACKUP_APP" ] && [ ! -e "$TARGET_APP" ]; then
        mv "$BACKUP_APP" "$TARGET_APP" 2>/dev/null || true
    fi
    fail "Failed to move ReArcReal.app into $INSTALL_DIR."
fi
STAGED_APP=""
rm -rf "$BACKUP_APP" 2>/dev/null || true
BACKUP_APP=""

/usr/bin/hdiutil detach -quiet "$MOUNT_POINT" 2>/dev/null || true
MOUNTED="0"

log "Installed ReArcReal $VERSION (build $BUILD) to $TARGET_APP."

if [ "${REARC_NO_LAUNCH:-0}" != "1" ]; then
    log "Launching ReArcReal..."
    /usr/bin/open -a "$TARGET_APP"
fi
