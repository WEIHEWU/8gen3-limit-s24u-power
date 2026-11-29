#!/system/bin/sh
# 模块卡片的操作按钮：点一下切换档位 smooth -> eco -> powersave -> smooth
MODDIR=${0%/*}
STATE=/data/adb/s24u-power
read -r cur < "$STATE/profile" 2>/dev/null
case "$cur" in
  smooth) next=eco ;;
  eco)    next=powersave ;;
  *)      next=smooth ;;
esac
sh "$MODDIR/apply.sh" "$next"
echo "已切换到 $next 档"
if [ -r "$STATE/caps" ]; then
  echo "--- 目标频率上限 ---"
  cat "$STATE/caps"
fi
if [ -r "$STATE/uclamp" ]; then
  echo "--- 后台 uclamp ---"
  cat "$STATE/uclamp"
fi
