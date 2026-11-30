#!/system/bin/sh
# Auto-detect sdcard path
SDCARD=$(echo ~ | cut -d'/' -f1-3)
WATCH_DIR="$SDCARD/AutoAPK"
TMP_DIR="/data/local/tmp/autoapk"
CONFIRM_TIMEOUT=30   # seconds; install is cancelled if no answer

mkdir -p "$WATCH_DIR" "$TMP_DIR"

# --- Notification backends ------------------------------------------------
# 1) app_process helper (notify.jar)  2) "cmd notification post"
# 3) Termux:API  4) log only
NOTIFY_JAR="/data/adb/modules/autoapk/notify.jar"
HELPER_OK=1
CMD_OK=0
cmd notification help 2>&1 | grep -qi "post" && CMD_OK=1

notify() {
    # $1 = tag/id, $2 = message (same tag updates the existing notification)
    if [ "$HELPER_OK" = "1" ] && [ -f "$NOTIFY_JAR" ]; then
        CLASSPATH="$NOTIFY_JAR" app_process /system/bin autoapk.Notify "$1" "$2" >/dev/null 2>&1 && return 0
        HELPER_OK=0
        log -p w -t "AutoAPK" "notify.jar failed, using fallback"
    fi
    if [ "$CMD_OK" = "1" ]; then
        cmd notification post -S bigtext -t "AutoAPK" "$1" "$2" >/dev/null 2>&1 && return 0
    fi
    if command -v termux-notification >/dev/null 2>&1; then
        termux-notification --id "$1" --title "AutoAPK" --content "$2" >/dev/null 2>&1 && return 0
    fi
    log -p i -t "AutoAPK" "$2"
}

# Wait until the file has finished copying (size must stop changing)
wait_stable() {
    prev=-1
    while true; do
        cur=$(stat -c %s "$1" 2>/dev/null || echo 0)
        [ "$cur" = "$prev" ] && return 0
        prev=$cur
        sleep 2
    done
}

# Vol+ = install (0), Vol- or timeout = cancel (1)
confirm_install() {
    name="$1"
    tag="autoapk_confirm"
    keyfile="$TMP_DIR/keys"
    : > "$keyfile"

    notify "$tag" "Install $name?  Vol+ = Yes  |  Vol- = No  (${CONFIRM_TIMEOUT}s)"

    timeout "$CONFIRM_TIMEOUT" getevent -l > "$keyfile" 2>/dev/null &
    gpid=$!

    while kill -0 "$gpid" 2>/dev/null; do
        if grep -qE 'KEY_VOLUMEUP +DOWN' "$keyfile"; then
            kill "$gpid" 2>/dev/null
            return 0
        fi
        if grep -qE 'KEY_VOLUMEDOWN +DOWN' "$keyfile"; then
            kill "$gpid" 2>/dev/null
            return 1
        fi
        sleep 1
    done
    return 1
}

while true; do
    for file in "$WATCH_DIR"/*.{apk,apks,xapk,apkm}; do
        [ -e "$file" ] || continue
        filename=$(basename "$file")
        ext="${filename##*.}"
        log -p i -t "AutoAPK" "Found: $filename"

        wait_stable "$file"

        if ! confirm_install "$filename"; then
            mv "$file" "$file.rejected"
            notify "autoapk_confirm" "Installation of $filename was cancelled."
            log -p i -t "AutoAPK" "Rejected: $filename"
            continue
        fi

        notify "autoapk_confirm" "Installing $filename..."

        case "$ext" in
            apk)
                pm install -r -d -g "$file"
                result=$?
                ;;
            apks|xapk|apkm)
                rm -rf "$TMP_DIR/$filename"
                mkdir -p "$TMP_DIR/$filename"
                busybox unzip -o "$file" -d "$TMP_DIR/$filename" > /dev/null 2>&1
                pm install-multiple -r -d -g "$TMP_DIR/$filename"/*.apk
                result=$?
                rm -rf "$TMP_DIR/$filename"
                ;;
            *) continue ;;
        esac

        if [ $result -eq 0 ]; then
            mv "$file" "$file.installed"
            notify "autoapk_confirm" "$filename installed successfully."
            log -p i -t "AutoAPK" "Success: $filename"
        else
            mv "$file" "$file.failed"
            notify "autoapk_confirm" "$filename failed to install (code: $result)."
            log -p e -t "AutoAPK" "Failed: $filename Code:$result"
        fi
        sleep 2
    done
    sleep 5
done