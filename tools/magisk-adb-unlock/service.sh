#!/system/bin/sh
# service.sh —— late_start service 阶段，等系统真正启动完成再补写一遍
# 防止 MIUI 在开机流程后段把 persist 属性改回 0，格式：时间戳 动作

MODDIR=${0%/*}
LOG=/data/adb/miui_adb_unlock.log

log() { echo "$(date '+%m-%d %H:%M:%S') $*" >> "$LOG"; }

# 最多等 180 秒到 boot_completed
i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ "$i" -lt 180 ]; do
  sleep 1
  i=$((i + 1))
done

# 给 SystemUI / 设置应用一点时间把开关状态同步完
sleep 5

set_prop() {
  resetprop "$1" "$2" >/dev/null 2>&1 || setprop "$1" "$2" >/dev/null 2>&1
}

set_prop persist.security.adbinput 1
set_prop persist.security.adbinstall 1

# com.android.shell 的 WRITE_SECURE_SETTINGS 被 MIUI 移除，只能以 root 身份写
settings put global adb_security_debug 1 >/dev/null 2>&1
settings put secure adb_security_debug 1 >/dev/null 2>&1

log "boot+${i}s  written: adbinput=$(getprop persist.security.adbinput) adbinstall=$(getprop persist.security.adbinstall) security_debug=$(settings get global adb_security_debug)"

# 日志只留最近 200 行，不无限增长
tail -n 200 "$LOG" > "$LOG.tmp" 2>/dev/null && mv -f "$LOG.tmp" "$LOG" 2>/dev/null

exit 0
