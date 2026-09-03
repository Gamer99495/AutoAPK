#!/system/bin/sh
# Auto-detect sdcard path
SDCARD=$(echo ~ | cut -d'/' -f1-3)
WATCH_DIR="$SDCARD/AutoAPK"
DONE_DIR="$WATCH_DIR"
TMP_DIR="/data/local/tmp/autoapk"

mkdir -p "$WATCH_DIR" "$TMP_DIR"

while true; do
    for file in "$WATCH_DIR"/*.{apk,apks,xapk,apkm}; do
        [ -e "$file" ] || continue
        filename=$(basename "$file")
        ext="${filename##*.}"
        log -p i -t "AutoAPK" "Found: $filename"
        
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
            log -p i -t "AutoAPK" "Success: $filename"
        else
            mv "$file" "$file.failed"
            log -p e -t "AutoAPK" "Failed: $filename Code:$result"
        fi
        sleep 2
    done
    sleep 5
done