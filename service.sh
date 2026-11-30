#!/system/bin/sh
MODDIR=${0%/*}
CONF_DIR=/data/adb/pen-buttons
CONF="$CONF_DIR/config.conf"
LOG=/data/local/tmp/pen_buttons.log

mkdir -p "$CONF_DIR"
if [ ! -f "$CONF" ]; then
    cp -f "$MODDIR/etc/config.conf" "$CONF" 2>/dev/null
fi

# 等系统启动完成，避免与开机阶段的输入初始化抢资源
i=0
while [ "$i" -lt 120 ]; do
    [ "$(getprop sys.boot_completed)" = "1" ] && break
    sleep 2
    i=$((i + 1))
done

pkill -f 'penbtnd' 2>/dev/null

if [ -f "$LOG" ]; then
    sz=$(wc -c < "$LOG" 2>/dev/null || echo 0)
    [ "$sz" -gt 1048576 ] && mv -f "$LOG" "$LOG.1"
fi

if [ ! -x "$MODDIR/bin/penbtnd" ]; then
    echo "$(date '+%F %T') bin/penbtnd missing or not executable" >> "$LOG"
    exit 0
fi

echo "$(date '+%F %T') starting penbtnd" >> "$LOG"
"$MODDIR/bin/penbtnd" --config "$CONF" >> "$LOG" 2>&1 &
