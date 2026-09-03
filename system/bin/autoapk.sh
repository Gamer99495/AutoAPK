#!/system/bin/sh
WATCH_DIR="/sdcard/AutoAPK"
DONE_DIR="$WATCH_DIR/.installed"
TMP_DIR="/data/local/tmp/autoapk"
mkdir -p "$WATCH_DIR" "$DONE_DIR" "$TMP_DIR"

while true; do
    for file in "$WATCH_DIR"/*; do
        [ -e "$file" ] || continue
        filename=$(basename "$file")
        ext="${filename##*.}"
        log -p i -t "AutoAPK" "Bulundu: $filename"
        
        case "$ext" in
            apk)
                pm install -r -d -g "$file"
                result=$?
                ;;
            apks|xapk)
                unzip -o "$file" -d "$TMP_DIR/$filename" > /dev/null 2>&1
                pm install-multiple -r -d -g "$TMP_DIR/$filename"/*.apk
                result=$?
                rm -rf "$TMP_DIR/$filename"
                ;;
            *) continue ;;
        esac
        
        if [ $result -eq 0 ]; then
            mv "$file" "$DONE_DIR/$filename"
            log -p i -t "AutoAPK" "Bitti: $filename"
        else
            mv "$file" "$WATCH_DIR/.failed_$filename"
            log -p e -t "AutoAPK" "Hata: $filename Kod:$result"
        fi
        sleep 4
    done
    sleep 5
done