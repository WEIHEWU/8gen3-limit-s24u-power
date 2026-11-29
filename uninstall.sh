#!/system/bin/sh
# 卸载模块时自动恢复原厂频率与后台 uclamp，不留任何内核残留
MODDIR=${0%/*}
[ -f /data/adb/s24u-power/apply.sh ] && sh /data/adb/s24u-power/apply.sh restore >/dev/null 2>&1
[ -f "$MODDIR/apply.sh" ] && sh "$MODDIR/apply.sh" restore >/dev/null 2>&1
rm -rf /data/adb/s24u-power
