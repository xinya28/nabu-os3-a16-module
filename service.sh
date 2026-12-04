#!/system/bin/sh
# 开机入口：等系统启动完成 → 应用配置 → 进入监督循环（看门狗 + 配置热生效）。

MODDIR=$(cd "${0%/*}" 2>/dev/null && pwd)
[ -n "$MODDIR" ] || MODDIR=/data/adb/modules/nabu_toolbox

CONF_DIR=/data/adb/nabu_toolbox
CONF="$CONF_DIR/config.conf"
LOG=/data/local/tmp/nabu_toolbox.log

mkdir -p "$CONF_DIR"
if [ ! -f "$CONF" ]; then
	cp -f "$MODDIR/etc/config.conf" "$CONF" 2>/dev/null
	chmod 644 "$CONF" 2>/dev/null
fi

i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ "$i" -lt 90 ]; do
	i=$((i + 1))
	sleep 2
done
sleep 5

echo "$(date '+%F %T') service.sh start" >> "$LOG"
sh "$MODDIR/apply.sh"

last=$(stat -c %Y "$CONF" 2>/dev/null)

while true; do
	sleep 60

	now=$(stat -c %Y "$CONF" 2>/dev/null)
	if [ "$now" != "$last" ]; then
		last=$now
		sh "$MODDIR/apply.sh"
	fi

	# 看门狗：perf HAL 会在运行期把迁移门限改回 ROM 默认值，发现就写回
	if [ "$(sed -n 's/^sched_enabled=//p' "$CONF" | head -1)" = "1" ]; then
		want_up=$(sed -n 's/^sched_upmigrate=//p' "$CONF" | head -1)
		want_dn=$(sed -n 's/^sched_downmigrate=//p' "$CONF" | head -1)
		[ -n "$want_up" ] || want_up=98
		[ -n "$want_dn" ] || want_dn=90
		cur_up=$(cat /proc/sys/kernel/sched_upmigrate 2>/dev/null | tr -s ' \t' ' ' | sed 's/ *$//')
		cur_dn=$(cat /proc/sys/kernel/sched_downmigrate 2>/dev/null | tr -s ' \t' ' ' | sed 's/ *$//')
		if [ "$cur_up" != "$want_up $want_up" ] || [ "$cur_dn" != "$want_dn $want_dn" ]; then
			echo "$(date '+%F %T') watchdog: up=[$cur_up] down=[$cur_dn] -> re-apply" >> "$LOG"
			sh "$MODDIR/apply.sh" sched
		fi
	fi

	# 守护进程掉线就拉起来（用 pidfile 判活，不依赖 ps 的输出可见性）
	if [ "$(sed -n 's/^pen_enabled=//p' "$CONF" | head -1)" = "1" ]; then
		pidf=/data/local/tmp/nabu_toolbox.penbtnd.pid
		if [ ! -f "$pidf" ] || ! kill -0 "$(cat "$pidf" 2>/dev/null)" 2>/dev/null; then
			sh "$MODDIR/apply.sh" >/dev/null 2>&1
		fi
	fi
	if [ "$(sed -n 's/^adb_keep_enabled=//p' "$CONF" | head -1)" = "1" ]; then
		pidf=/data/local/tmp/nabu_toolbox.adb_keep.pid
		if [ ! -f "$pidf" ] || ! kill -0 "$(cat "$pidf" 2>/dev/null)" 2>/dev/null; then
			sh "$MODDIR/apply.sh" >/dev/null 2>&1
		fi
	fi
done
