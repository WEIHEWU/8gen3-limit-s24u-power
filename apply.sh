#!/system/bin/sh
# S24U (SM-S928B) 省电流畅版 v3.1 核心脚本 (author: wu)
# 特性：自动识别 cluster（修复 A720 大核倒挂）+ GPU 限频 + 后台 uclamp 限流
#       + 零子进程 watchdog + 停用/卸载自动恢复原厂 + 动态中文状态展示
# 用法: sh apply.sh [smooth|eco|powersave|restore]
# 无参数 = 沿用上次档位（首次默认 smooth）

MODDIR=${0%/*}
STATE=/data/adb/s24u-power
LIVE_MOD=/data/adb/modules/limit_8gen3
UPDATE_MOD=/data/adb/modules_update/limit_8gen3
BASE=/sys/devices/system/cpu/cpufreq
GPU_DIR=/sys/class/kgsl/kgsl-3d0/devfreq
WD_DELAY=15

update_mod_desc() {
  _desc=$1
  [ -n "$_desc" ] || return 0
  for _f in "$LIVE_MOD/module.prop" "$UPDATE_MOD/module.prop" "$MODDIR/module.prop"; do
    [ -f "$_f" ] && [ -w "$_f" ] || continue
    _tmp="$STATE/.modprop.tmp"
    : > "$_tmp"
    _wrote=0
    while IFS= read -r _line || [ -n "$_line" ]; do
      case "$_line" in
        description=*)
          echo "description=$_desc" >> "$_tmp"
          _wrote=1
          ;;
        *)
          echo "$_line" >> "$_tmp"
          ;;
      esac
    done < "$_f"
    [ "$_wrote" = "0" ] && echo "description=$_desc" >> "$_tmp"
    cat "$_tmp" > "$_f" 2>/dev/null
    rm -f "$_tmp"
  done
}

restore() {
  if [ -f "$STATE/wd.pid" ]; then
    read -r _oldpid < "$STATE/wd.pid" 2>/dev/null
    [ -n "$_oldpid" ] && [ "$_oldpid" != "$$" ] && kill "$_oldpid" 2>/dev/null
    rm -f "$STATE/wd.pid"
  fi
  if [ -s "$STATE/clusters" ]; then
    while read -r _role _bn _m; do
      [ -w "$BASE/$_bn/scaling_max_freq" ] && echo "$_m" > "$BASE/$_bn/scaling_max_freq" 2>/dev/null
    done < "$STATE/clusters"
  else
    for _p in "$BASE"/policy*; do
      [ -r "$_p/cpuinfo_max_freq" ] && [ -w "$_p/scaling_max_freq" ] || continue
      read -r _m < "$_p/cpuinfo_max_freq" 2>/dev/null
      [ -n "$_m" ] && echo "$_m" > "$_p/scaling_max_freq" 2>/dev/null
    done
  fi
  if [ -w "$GPU_DIR/max_freq" ]; then
    if [ -s "$STATE/gpu.bak" ]; then
      read -r _gmax < "$STATE/gpu.bak" 2>/dev/null
      [ -n "$_gmax" ] && echo "$_gmax" > "$GPU_DIR/max_freq" 2>/dev/null
    else
      echo 1000000000 > "$GPU_DIR/max_freq" 2>/dev/null
    fi
  fi
  if [ -s "$STATE/uclamp.bak" ]; then
    while IFS='|' read -r _n _v; do
      [ -w "$_n" ] && [ -n "$_v" ] && echo "$_v" > "$_n" 2>/dev/null
    done < "$STATE/uclamp.bak"
  else
    for _g in background system-background; do
      _n="/dev/cpuctl/$_g/cpu.uclamp.max"
      [ -w "$_n" ] && echo max > "$_n" 2>/dev/null
    done
  fi
  rm -f "$STATE/caps" "$STATE/uclamp" "$STATE/gpu.bak" "$STATE/uclamp.bak" "$STATE/profile"
  update_mod_desc "【已恢复原厂】专为 S24U 打造：点击【操作】按钮可重新启用省电流畅模式。"
  echo "已恢复原厂频率与后台设置"
}

# watchdog 内部入口（全程内置 read，无多余子进程）
if [ "$1" = "_wd" ]; then
  echo $$ > "$STATE/wd.pid"
  while [ -f "$STATE/wd.pid" ]; do
    read -r _wpid < "$STATE/wd.pid" 2>/dev/null
    [ "$_wpid" = "$$" ] || break
    # 检测模块被停用或卸载，立即自动恢复原厂并退出
    if [ -f "$LIVE_MOD/disable" ] || [ -f "$LIVE_MOD/remove" ] || { [ ! -d "$LIVE_MOD" ] && [ ! -d "$UPDATE_MOD" ]; }; then
      restore >/dev/null 2>&1
      exit 0
    fi
    [ -r "$STATE/enforce.sh" ] && . "$STATE/enforce.sh"
    sleep "$WD_DELAY"
  done
  exit 0
fi

mkdir -p "$STATE" 2>/dev/null

case "$1" in
  restore|0|恢复原厂)
    restore
    exit 0
    ;;
esac

set_profile() {
  case "$1" in
    smooth|1|日常流畅档)
      prof=smooth
      PROF_CN="日常流畅档"
      MOD_DESC="【当前：日常流畅档】专为 S24U 打造：前台保 120Hz 丝滑，锁死后台偷跑，削减峰值发热。点击【操作】按钮一键切换档位。"
      P_PRIME=85; P_BIG=82; P_MID=80; P_LIT=90
      GPU_CAP=770000000
      UCLAMP_BG=40; UCLAMP_SYSBG=50
      ;;
    eco|2|均衡省电档)
      prof=eco
      PROF_CN="均衡省电档"
      MOD_DESC="【当前：均衡省电档】专为 S24U 打造：深度省电更清凉，保持 120Hz 高刷（适合外出/刷视频）。点击【操作】按钮一键切换档位。"
      P_PRIME=78; P_BIG=73; P_MID=70; P_LIT=80
      GPU_CAP=680000000
      UCLAMP_BG=30; UCLAMP_SYSBG=40
      ;;
    powersave|max|3|极限省电档)
      prof=powersave
      PROF_CN="极限省电档"
      MOD_DESC="【当前：极限省电档】专为 S24U 打造：大幅压低性能上限，优先保住电量（适合低电量应急）。点击【操作】按钮一键切换档位。"
      P_PRIME=68; P_BIG=62; P_MID=60; P_LIT=75
      GPU_CAP=578000000
      UCLAMP_BG=20; UCLAMP_SYSBG=30
      ;;
    *)
      echo "可用档位：日常流畅档(smooth) / 均衡省电档(eco) / 极限省电档(powersave) / 恢复原厂(restore)"
      exit 1
      ;;
  esac
}

if [ -n "$1" ]; then
  prof=$1
else
  read -r prof < "$STATE/profile" 2>/dev/null
  [ -n "$prof" ] || prof=smooth
fi
set_profile "$prof"
echo "$prof" > "$STATE/profile"

# 同步最新脚本到固定状态目录，避免 modules_update 移动后 watchdog 路径失效
if [ "$MODDIR" != "$STATE" ]; then
  cp -f "$MODDIR/apply.sh" "$STATE/apply.sh" 2>/dev/null
  cp -f "$MODDIR/enforce.sh" "$STATE/enforce.sh" 2>/dev/null
  chmod 0755 "$STATE/apply.sh" "$STATE/enforce.sh" 2>/dev/null
fi

# 首次探测 cluster（按硬件上限排序，不硬编码 policy 号）
if [ ! -s "$STATE/clusters" ]; then
  : > "$STATE/clusters.raw"
  for p in "$BASE"/policy*; do
    [ -r "$p/cpuinfo_max_freq" ] || continue
    read -r m < "$p/cpuinfo_max_freq" 2>/dev/null || continue
    [ -n "$m" ] && echo "$m ${p##*/}" >> "$STATE/clusters.raw"
  done
  : > "$STATE/clusters"
  i=0
  sort -nr "$STATE/clusters.raw" > "$STATE/clusters.sorted"
  while read -r m bn; do
    i=$((i + 1))
    case $i in 1) r=prime;; 2) r=big;; 3) r=mid;; *) r=little;; esac
    echo "$r $bn $m" >> "$STATE/clusters"
  done < "$STATE/clusters.sorted"
  rm -f "$STATE/clusters.raw" "$STATE/clusters.sorted"
fi

# 备份 GPU 硬件原厂上限（优先从可用频点表取最大值，避免安装时受温控影响）
if [ ! -s "$STATE/gpu.bak" ] && [ -w "$GPU_DIR/max_freq" ]; then
  gbest=0
  if [ -r "$GPU_DIR/available_frequencies" ]; then
    for f in $(cat "$GPU_DIR/available_frequencies" 2>/dev/null); do
      [ "$f" -gt "$gbest" ] 2>/dev/null && gbest=$f
    done
  fi
  if [ "$gbest" -gt 0 ]; then
    echo "$gbest" > "$STATE/gpu.bak"
  else
    cat "$GPU_DIR/max_freq" 2>/dev/null > "$STATE/gpu.bak"
  fi
fi

# 备份后台 uclamp 原始值（只备份一次）
if [ ! -s "$STATE/uclamp.bak" ]; then
  : > "$STATE/uclamp.bak"
  for g in background system-background; do
    n="/dev/cpuctl/$g/cpu.uclamp.max"
    [ -w "$n" ] || continue
    read -r v < "$n" 2>/dev/null
    [ -n "$v" ] && echo "$n|$v" >> "$STATE/uclamp.bak"
  done
fi

# 生成 CPU/GPU 目标上限表
: > "$STATE/caps"
while read -r role bn m; do
  case $role in prime) pct=$P_PRIME;; big) pct=$P_BIG;; mid) pct=$P_MID;; *) pct=$P_LIT;; esac
  cap=$((m * pct / 100))
  best=0
  for f in $(cat "$BASE/$bn/scaling_available_frequencies" 2>/dev/null); do
    if [ "$f" -le "$cap" ] && [ "$f" -gt "$best" ]; then best=$f; fi
  done
  [ "$best" -gt 0 ] || best=$cap
  echo "$bn $best" >> "$STATE/caps"
done < "$STATE/clusters"

if [ -w "$GPU_DIR/max_freq" ]; then
  best=0
  for f in $(cat "$GPU_DIR/available_frequencies" 2>/dev/null); do
    if [ "$f" -le "$GPU_CAP" ] && [ "$f" -gt "$best" ]; then best=$f; fi
  done
  [ "$best" -gt 0 ] || best=$GPU_CAP
  echo "GPU $best" >> "$STATE/caps"
fi

# 生成后台 uclamp 目标表（前台 top-app/foreground 保持满血不动）
: > "$STATE/uclamp"
[ -w /dev/cpuctl/background/cpu.uclamp.max ] &&
  echo "/dev/cpuctl/background/cpu.uclamp.max $UCLAMP_BG" >> "$STATE/uclamp"
[ -w /dev/cpuctl/system-background/cpu.uclamp.max ] &&
  echo "/dev/cpuctl/system-background/cpu.uclamp.max $UCLAMP_SYSBG" >> "$STATE/uclamp"

# 首次/切换档位时强制写入一次，确保内核用户态投票立刻更新
sh "$STATE/enforce.sh" --force >/dev/null 2>&1

# 重启 watchdog（使用固定路径 $STATE/apply.sh）
if [ -f "$STATE/wd.pid" ]; then
  read -r _oldpid < "$STATE/wd.pid" 2>/dev/null
  [ -n "$_oldpid" ] && kill "$_oldpid" 2>/dev/null
  rm -f "$STATE/wd.pid"
fi
nohup sh "$STATE/apply.sh" _wd >/dev/null 2>&1 &
echo $! > "$STATE/wd.pid"

# 同步更新模块卡片简介中的当前中文模式
update_mod_desc "$MOD_DESC"

echo "已启用：${PROF_CN}"
