#!/system/bin/sh
MODDIR=${0%/*}

# 1. Telefon tam açılana kadar bekle
until [ "$(getprop sys.boot_completed)" = "1" ]; do
  sleep 2
done

# 2. Klasör yolunu otomatik bul: hem /sdcard hem /storage/emulated/0
SDCARD=$(echo ~ | cut -d'/' -f1-3)
TARGET_DIR="$SDCARD/AutoAPK"

# 3. Klasörü oluştur
mkdir -p "$TARGET_DIR"
chmod 777 "$TARGET_DIR"

# 4. autoapk.sh i arka planda başlat
/system/bin/autoapk.sh &