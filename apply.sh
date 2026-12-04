#!/system/bin/sh
# 按配置应用/还原各项功能。service.sh（开机、看门狗）与 WebUI（保存后）都会调用。
#   apply.sh        全部应用
#   apply.sh sched  只处理调度（看门狗用）

MODDIR=$(cd "${0%/*}" 2>/dev/null && pwd)
[ -n "$MODDIR" ] || MODDIR=/data/adb/modules/nabu_toolbox

CONF=/data/adb/nabu_toolbox/config.conf
LOG=/data/local/tmp/nabu_toolbox.log

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }
cfg() { sed -n "s/^$1=//p" "$CONF" 2>/dev/null | head -1; }
val() { v=$(cfg "$1"); [ -n "$v" ] || v=$2; echo "$v"; }

# 串行化：WebUI 保存与 service.sh 的监督循环可能同时调用，并发会拉起重复的守护进程。
# 锁里记 pid，持有者已消失就接管，避免进程被杀后留下死锁让所有开关失效。
LOCK=/data/local/tmp/nabu_toolbox.apply.lock
if ! mkdir "$LOCK" 2>/dev/null; then
	holder=$(cat "$LOCK/pid" 2>/dev/null)
	if [ -n "$holder" ] && kill -0 "$holder" 2>/dev/null; then
		exit 0
	fi
	rm -rf "$LOCK"
	mkdir "$LOCK" 2>/dev/null || exit 0
fi
echo $$ > "$LOCK/pid"
trap 'rm -rf "$LOCK" 2>/dev/null' EXIT INT TERM

apply_sched() {
	if [ "$(cfg sched_enabled)" = "1" ]; then
		up=$(val sched_upmigrate 98)
		down=$(val sched_downmigrate 90)
		rot=$(val sched_rotate_big 0)
		url=$(val sched_up_rate_limit_us 20000)
		drl=$(val sched_down_rate_limit_us 30000)
		bg=$(val cpuset_background 0-1)
		sbg=$(val cpuset_system_background 0-2)
		echo "$up $up" > /proc/sys/kernel/sched_upmigrate 2>/dev/null
		echo "$down $down" > /proc/sys/kernel/sched_downmigrate 2>/dev/null
		echo "$rot" > /proc/sys/kernel/sched_walt_rotate_big_tasks 2>/dev/null
		for p in /sys/devices/system/cpu/cpufreq/policy*; do
			[ -w "$p/schedutil/up_rate_limit_us" ] || continue
			echo "$url" > "$p/schedutil/up_rate_limit_us" 2>/dev/null
			echo "$drl" > "$p/schedutil/down_rate_limit_us" 2>/dev/null
		done
		echo "$bg" > /dev/cpuset/background/cpus 2>/dev/null
		echo "$sbg" > /dev/cpuset/system-background/cpus 2>/dev/null
		log "sched on: up=$up down=$down rot=$rot rate=$url/$drl cpuset=$bg/$sbg"
	else
		# ROM 默认值，详见 README 的对照表
		echo "95 95" > /proc/sys/kernel/sched_upmigrate 2>/dev/null
		echo "85 85" > /proc/sys/kernel/sched_downmigrate 2>/dev/null
		echo 1 > /proc/sys/kernel/sched_walt_rotate_big_tasks 2>/dev/null
		for p in /sys/devices/system/cpu/cpufreq/policy*; do
			[ -w "$p/schedutil/up_rate_limit_us" ] || continue
			echo 0 > "$p/schedutil/up_rate_limit_us" 2>/dev/null
			echo 1000 > "$p/schedutil/down_rate_limit_us" 2>/dev/null
		done
		echo "0-2" > /dev/cpuset/background/cpus 2>/dev/null
		echo "0-3" > /dev/cpuset/system-background/cpus 2>/dev/null
		log "sched off: rom defaults restored"
	fi
}

adb_running() {
	pidf=/data/local/tmp/nabu_toolbox.adb_keep.pid
	[ -f "$pidf" ] || return 1
	kill -0 "$(cat "$pidf" 2>/dev/null)" 2>/dev/null
}

adb_count() {
	ps -A -o ARGS 2>/dev/null | grep -c '[a]db_keep\.sh'
}

kill_all_adb() {
	for p in $(ps -A -o PID,ARGS 2>/dev/null | grep '[a]db_keep\.sh' | awk '{print $1}'); do
		kill -9 "$p" 2>/dev/null
	done
	rm -f /data/local/tmp/nabu_toolbox.adb_keep.pid
}

apply_adb() {
	want=$(cfg adb_keep_enabled)
	if [ "$want" = "1" ]; then
		n=$(adb_count)
		if [ "$n" -gt 1 ]; then
			kill_all_adb
			sleep 1
			log "adb: $n instances found, killed all"
		fi
		if adb_running; then
			log "adb: enabled, already running"
		else
			sh "$MODDIR/adb_keep.sh" >/dev/null 2>&1 &
			echo $! > /data/local/tmp/nabu_toolbox.adb_keep.pid
			sleep 1
			log "adb: enabled, started (running=$(adb_running && echo yes || echo no))"
		fi
	else
		if [ "$(adb_count)" -gt 0 ]; then
			kill_all_adb
			sleep 1
			log "adb: disabled, stopped"
		else
			log "adb: disabled, already stopped"
		fi
	fi
}

pen_running() {
	pidf=/data/local/tmp/nabu_toolbox.penbtnd.pid
	[ -f "$pidf" ] || return 1
	kill -0 "$(cat "$pidf" 2>/dev/null)" 2>/dev/null
}

pen_count() {
	ps -A -o ARGS 2>/dev/null | grep -c '[p]enbtnd --config'
}

kill_all_pen() {
	for p in $(ps -A -o PID,ARGS 2>/dev/null | grep '[p]enbtnd --config' | awk '{print $1}'); do
		kill -9 "$p" 2>/dev/null
	done
	rm -f /data/local/tmp/nabu_toolbox.penbtnd.pid
}

apply_pen() {
	if [ "$(cfg pen_enabled)" = "1" ]; then
		if [ ! -x "$MODDIR/bin/penbtnd" ]; then
			log "bin/penbtnd missing or not executable"
			return
		fi
		n=$(pen_count)
		if [ "$n" -gt 1 ]; then
			kill_all_pen
			sleep 1
			log "pen: $n instances found, killed all"
			n=0
		fi
		if pen_running; then
			log "pen: enabled, already running"
		else
			"$MODDIR/bin/penbtnd" --config "$CONF" >> "$LOG" 2>&1 &
			echo $! > /data/local/tmp/nabu_toolbox.penbtnd.pid
			sleep 1
			log "pen: enabled, started (running=$(pen_running && echo yes || echo no))"
		fi
	else
		if [ "$(pen_count)" -gt 0 ]; then
			kill_all_pen
			sleep 1
			log "pen: disabled, stopped"
		else
			log "pen: disabled, already stopped"
		fi
	fi
}

report_battery() {
	if [ "$(cfg battery_overlay_enabled)" = "1" ]; then
		if [ -e /product/overlay/BatteryCapacity.apk ]; then
			log "battery overlay: active"
		else
			log "battery overlay: enabled, takes effect after reboot"
		fi
	else
		log "battery overlay: disabled (needs reboot to take effect either way)"
	fi
}

case "$1" in
	sched) apply_sched ;;
	*) apply_sched; apply_adb; apply_pen; report_battery ;;
esac
