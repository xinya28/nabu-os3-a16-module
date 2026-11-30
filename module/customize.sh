#!/system/bin/sh
# KernelSU / BakaSU 安装时执行一次，只确保脚本可执行。
chmod 0755 "$MODPATH/service.sh" 2>/dev/null
chmod 0644 "$MODPATH/module.prop" 2>/dev/null
ui_print "nabu_tuning: 调度与核心分配固化已安装"
