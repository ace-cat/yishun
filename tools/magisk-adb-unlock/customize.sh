#!/system/bin/sh
# customize.sh —— 安装阶段由 install_module 调用，只做提示与权限设置

ui_print " "
ui_print "********************************"
ui_print "  MIUI ADB 全解锁  v1.0"
ui_print "  作者: ace-cat & 好猫"
ui_print "********************************"
ui_print " "
ui_print "- 写入 persist.security.adbinput   (USB 调试安全设置 / input / pm grant)"
ui_print "- 写入 persist.security.adbinstall (USB 安装 / adb install)"
ui_print "- 写入 settings adb_security_debug"
ui_print " "
ui_print "- 属性为动态读取，写入后立即生效"
ui_print "- 开机时由 post-fs-data 与 service 双保险重写"
ui_print "- 卸载本模块会自动把三项还原为 0"
ui_print " "

set_perm_recursive "$MODPATH" 0 0 0755 0755
