#!/system/bin/sh
# 卸载时清理日志；运行时写入的 sysfs 值会在下次重启自动失效。
rm -f /data/adb/nabu_tuning.log
