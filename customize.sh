##########################################################################################
#
# Magisk / KernelSU 模块安装脚本
# S24U 8gen3 省电流畅版 v3.1 (author: wu)
#
##########################################################################################

SKIPUNZIP=0
ASH_STANDALONE=0

REPLACE="
"

# 设置权限（默认 0755/0644，所有脚本 0755）
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/apply.sh" 0 0 0755
set_perm "$MODPATH/enforce.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755

# KernelSU 安装时会直接执行 customize.sh（不会调用 on_install），此处立即生效
ui_print "- S24U 8gen3 省电流畅版 v3.1 (作者: wu)"
ui_print "- 正在启用默认模式：【日常流畅档】"
sh "$MODPATH/apply.sh" smooth >/dev/null 2>&1
ui_print "- 已生效！点击模块卡片【操作】按钮可随时切换档位"

# 兼容 Magisk update-binary 中的 on_install 调用，避免重复执行
on_install() { :; }
