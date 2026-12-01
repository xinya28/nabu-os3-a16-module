#!/system/bin/sh
# 卸载钩子：停进程、删配置；把被合并的四个旧模块恢复为启用状态。

pkill -f "penbtnd --config" 2>/dev/null
pkill -f adb_keep.sh 2>/dev/null

rm -rf /data/adb/nabu_toolbox
rm -f /data/local/tmp/nabu_toolbox.log

for m in nabu_tuning battery_capacity_fix adb_keep_enabled nabu_pen_buttons; do
	d=/data/adb/modules/$m
	[ -d "$d" ] || continue
	rm -f "$d/disable"
done
