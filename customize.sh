#!/system/bin/sh
# 安装钩子：设置权限、初始化配置、停用被合并的旧模块、导入旧的侧键配置。
# ksud 解压 zip 时不保留 Unix 权限位，必须在这里显式设置。

set_perm_recursive "$MODPATH/bin" 0 0 0755 0755 2>/dev/null
set_perm_recursive "$MODPATH/overlay" 0 0 0755 0644 2>/dev/null
for f in service.sh apply.sh adb_keep.sh post-fs-data.sh uninstall.sh; do
	set_perm "$MODPATH/$f" 0 0 0755 2>/dev/null
done
set_perm "$MODPATH/module.prop" 0 0 0644 2>/dev/null

CONF_DIR=/data/adb/nabu_toolbox
CONF="$CONF_DIR/config.conf"
mkdir -p "$CONF_DIR"
if [ ! -f "$CONF" ]; then
	cp -f "$MODPATH/etc/config.conf" "$CONF"
	chmod 644 "$CONF"
fi

# 导入旧侧键模块的配置（只在第一次安装时做一次）
OLD=/data/adb/pen-buttons/config.conf
if [ -f "$OLD" ] && [ ! -f "$CONF_DIR/.migrated" ]; then
	for k in device_name long_ms double_ms front_single front_double front_long rear_single rear_double rear_long; do
		v=$(sed -n "s/^$k=//p" "$OLD" 2>/dev/null | head -1)
		[ -n "$v" ] || continue
		if grep -q "^$k=" "$CONF"; then
			sed -i "s|^$k=.*|$k=$v|" "$CONF"
		else
			echo "$k=$v" >> "$CONF"
		fi
	done
	touch "$CONF_DIR/.migrated"
	ui_print "- 已导入旧的侧键配置"
fi

# 停用被合并的四个旧模块（保留其目录与数据，重启后不再加载）
for m in nabu_tuning battery_capacity_fix adb_keep_enabled nabu_pen_buttons; do
	d=/data/adb/modules/$m
	[ -d "$d" ] || continue
	touch "$d/disable" 2>/dev/null
	pkill -f "$m/service.sh" 2>/dev/null
	ui_print "- 已停用旧模块 $m（目录保留，可随时恢复）"
done
pkill -f "penbtnd --config /data/adb/pen-buttons" 2>/dev/null

ui_print "- 配置：/data/adb/nabu_toolbox/config.conf"
ui_print "- 重启后生效；调度/ADB/侧键也可在 WebUI 里当场开关"
