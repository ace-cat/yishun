#!/system/bin/sh
# post-fs-data.sh —— 最早阶段：/data 已挂载，property_service 已在运行
# MIUI 把 adb 能力拆成三条，这里先把两条 persist 属性写开
#   persist.security.adbinput   = USB 调试（安全设置）→ input / pm grant / settings put
#   persist.security.adbinstall = USB 安装          → adb install
# 该属性被系统动态读取，写入即生效，不需要重启

MODDIR=${0%/*}

set_prop() {
  resetprop "$1" "$2" >/dev/null 2>&1 || setprop "$1" "$2" >/dev/null 2>&1
}

set_prop persist.security.adbinput 1
set_prop persist.security.adbinstall 1

exit 0
