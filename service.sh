#!/system/bin/sh
# late_start service：软重启/开机时自动应用
MODDIR=${0%/*}
[ -f "$MODDIR/disable" ] && exit 0
sh "$MODDIR/apply.sh" >/dev/null 2>&1
exit 0
