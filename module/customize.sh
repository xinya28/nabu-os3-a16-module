#!/system/bin/sh
# KernelSU install-time hook.
# The module needs no patching: service.sh is started by KernelSU after boot and
# restores the last known USB-debugging state from /data/adb/adb_keep_enabled.state.

ui_print "- ADB 保持开启：开机自动恢复 USB 调试开关（重启后生效）"

chmod 0755 "$MODPATH/service.sh" 2>/dev/null
chmod 0755 "$MODPATH/uninstall.sh" 2>/dev/null
chmod 0644 "$MODPATH/module.prop" 2>/dev/null
