#!/system/bin/sh
# 静态 RRO 投递：把 BatteryCapacity.apk 叠到 /product/overlay 上，供 PackageManager 在
# system_server 启动前扫描到。必须在 post-fs-data 阶段执行，所以受配置控制、改动需重启生效。
#
# ROM 没有 /system/overlay，且 KSU 的模块挂载无法在 /system 下新建顶层目录；
# /product/overlay 本身是挂载点，可以作为 upper 层叠加，ROM 自带 overlay 留在下层继续生效。

MODDIR=$(cd "${0%/*}" 2>/dev/null && pwd)
[ -n "$MODDIR" ] || MODDIR=/data/adb/modules/nabu_toolbox

CONF=/data/adb/nabu_toolbox/config.conf
LOG=/data/local/tmp/nabu_toolbox.log

enabled=$(sed -n 's/^battery_overlay_enabled=//p' "$CONF" 2>/dev/null | head -1)
if [ "$enabled" = "0" ]; then
	echo "$(date '+%F %T') post-fs-data: battery overlay disabled, skip" >> "$LOG"
	exit 0
fi

if [ -e /product/overlay/BatteryCapacity.apk ]; then
	exit 0
fi

mount -t overlay overlay \
	-o "lowerdir=$MODDIR/overlay:/product/overlay" \
	/product/overlay
chmod 0644 /product/overlay/BatteryCapacity.apk 2>/dev/null
echo "$(date '+%F %T') post-fs-data: battery overlay mounted" >> "$LOG"
