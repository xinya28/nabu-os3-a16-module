#!/system/bin/sh
# KernelSU uninstall hook: drop the cached state and the log so a reinstall
# starts from a clean slate. Nothing outside /data/adb and /data/local/tmp is touched.

rm -f /data/adb/adb_keep_enabled.state
rm -f /data/local/tmp/adb_keep.log
