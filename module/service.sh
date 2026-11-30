#!/system/bin/sh
# nabu 调度与核心分配固化
#
# 内核侧能固化的是 sched 迁移门限（已由 patches/0004-sched-energy-margins.patch
# 写进 fair.c）。本脚本负责内核改不了、或者会被 ROM 在启动时覆盖的部分：
#
#   * sched_walt_rotate_big_tasks —— ROM 启动后写成 1，内核默认值是 0
#   * schedutil 的 up/down_rate_limit_us —— ROM 启动后是 0 / 1000
#   * /dev/cpuset 的 CPU 分配 —— 由 init.rc 决定，内核无法干预
#
# 数值依据（平板实测，固定 md5 工作量 + 电池侧功率，同一工况锁频）：
#   小核 @1785 MHz  182 MB/s  净增 +35 mA
#   大核 @1805 MHz  262 MB/s  净增 +117 mA
#   大核 @2419 MHz  347 MB/s  净增 +169 mA
# 即小核每单位工作约大核的 1/2.5，所以中等负载不该随便上大核。

LOG=/data/adb/nabu_tuning.log

log() { echo "$*" >> "$LOG"; }

apply_margins() {
	# 内核已打补丁时这两项本来就是 98/90，写一遍是幂等的；
	# 没打补丁的老内核也能拿到同样效果。
	echo "98 98" > /proc/sys/kernel/sched_upmigrate 2>/dev/null
	echo "90 90" > /proc/sys/kernel/sched_downmigrate 2>/dev/null
}

apply_walt() {
	# 0 = 不把重负载在三个大核之间轮转，保住 cache 局部性。
	echo 0 > /proc/sys/kernel/sched_walt_rotate_big_tasks 2>/dev/null
}

apply_rate_limit() {
	for p in /sys/devices/system/cpu/cpufreq/policy*; do
		[ -w "$p/schedutil/up_rate_limit_us" ] || continue
		echo 20000 > "$p/schedutil/up_rate_limit_us" 2>/dev/null
		echo 30000 > "$p/schedutil/down_rate_limit_us" 2>/dev/null
	done
}

apply_cpuset() {
	# 后台任务压到两颗小核；系统常驻服务占三颗，留一颗给前台。
	echo 0-1 > /dev/cpuset/background/cpus 2>/dev/null
	echo 0-2 > /dev/cpuset/system-background/cpus 2>/dev/null
}

apply_all() {
	apply_margins
	apply_walt
	apply_rate_limit
	apply_cpuset
}

report() {
	log "--- $(date '+%Y-%m-%d %H:%M:%S') ---"
	log "upmigrate      = $(cat /proc/sys/kernel/sched_upmigrate 2>/dev/null)"
	log "downmigrate    = $(cat /proc/sys/kernel/sched_downmigrate 2>/dev/null)"
	log "rotate_big     = $(cat /proc/sys/kernel/sched_walt_rotate_big_tasks 2>/dev/null)"
	for p in /sys/devices/system/cpu/cpufreq/policy*; do
		[ -r "$p/schedutil/up_rate_limit_us" ] || continue
		log "$(basename $p) up=$(cat $p/schedutil/up_rate_limit_us) down=$(cat $p/schedutil/down_rate_limit_us)"
	done
	log "cpuset background        = $(cat /dev/cpuset/background/cpus 2>/dev/null)"
	log "cpuset system-background = $(cat /dev/cpuset/system-background/cpus 2>/dev/null)"
}

: > "$LOG"
log "nabu_tuning service.sh 启动"

# 等系统启动完成，避免被 init 稍后的写入覆盖。
n=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ $n -lt 60 ]; do
	n=$((n + 1))
	sleep 2
done
log "boot_completed 等待 ${n} 次轮询"

apply_all
sleep 20
# 再写一遍：ActivityManager 拉起常驻进程期间 cpuset 可能被重设。
apply_all
report
log "完成"
exit 0
