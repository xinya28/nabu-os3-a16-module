#!/system/bin/sh
# ksud 解压模块 zip 时不保留 Unix 权限位，必须在这里显式设置，否则 bin/penbtnd 不可执行。
set_perm_recursive "$MODPATH/bin" 0 0 0755 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755

mkdir -p /data/adb/pen-buttons
if [ ! -f /data/adb/pen-buttons/config.conf ]; then
    cp -f "$MODPATH/etc/config.conf" /data/adb/pen-buttons/config.conf
    chmod 644 /data/adb/pen-buttons/config.conf
fi
