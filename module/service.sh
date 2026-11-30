#!/system/bin/sh
# ADB 保持开启：开机把上次的 USB 调试开关状态恢复回去。
# 小米/HyperOS 会在重启后把“USB 调试”关掉，这里在系统启动完成后重新打开。
# 状态文件：/data/adb/adb_keep_enabled.state  （0=上次是关闭，1=上次是开启）
# 日志：/data/local/tmp/adb_keep.log

MODDIR=${0%/*}
STATE=/data/adb/adb_keep_enabled.state
LOG=/data/local/tmp/adb_keep.log

exec >>"$LOG" 2>&1
echo "=== $(date) adb_keep service start"

# 等系统启动完成（最多 3 分钟）
i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ "$i" -lt 180 ]; do
    sleep 1
    i=$((i + 1))
done
sleep 5

want=1
if [ -s "$STATE" ]; then
    want=$(cat "$STATE" 2>/dev/null)
fi
case "$want" in
    0|1) ;;
    *) want=1 ;;
esac
echo "restore want=$want  adb_enabled=$(settings get global adb_enabled)  sys.usb.config=$(getprop sys.usb.config)"

apply() {
    settings put global development_settings_enabled 1 2>/dev/null
    settings put global adb_enabled "$1" 2>/dev/null
    if [ "$1" = "1" ]; then
        case "$(getprop sys.usb.config)" in
            *adb*) ;;
            *)
                setprop persist.sys.usb.config adb 2>/dev/null
                setprop sys.usb.config mtp,adb 2>/dev/null
                setprop ctl.start adbd 2>/dev/null
                ;;
        esac
    fi
}

# 启动后一段时间内反复确认，防止 ROM 在稍后再次重置
n=0
while [ "$n" -lt 9 ]; do
    n=$((n + 1))
    apply "$want"
    sleep 10
    cur=$(settings get global adb_enabled 2>/dev/null)
    echo "[$n] adb_enabled=$cur sys.usb.config=$(getprop sys.usb.config)"
    if [ "$cur" = "$want" ] && [ "$n" -ge 2 ]; then
        break
    fi
done

# 之后只记录当前状态，供下次开机恢复
while true; do
    sleep 30
    cur=$(settings get global adb_enabled 2>/dev/null)
    case "$cur" in
        0|1) echo "$cur" > "$STATE" ;;
    esac
done
