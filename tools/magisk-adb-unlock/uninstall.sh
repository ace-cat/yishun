#!/system/bin/sh
# uninstall.sh —— 模块被卸载时执行（Magisk 会先标记，下次开机运行本脚本）
# 把三条开关全部还原为初始状态，不留痕迹

set_prop() {
  resetprop "$1" "$2" >/dev/null 2>&1 || setprop "$1" "$2" >/dev/null 2>&1
}

set_prop persist.security.adbinput 0
set_prop persist.security.adbinstall 0

settings put global adb_security_debug 0 >/dev/null 2>&1
settings put secure adb_security_debug 0 >/dev/null 2>&1

echo "$(date '+%m-%d %H:%M:%S') uninstalled: restored all to 0" >> /data/adb/miui_adb_unlock.log

exit 0
