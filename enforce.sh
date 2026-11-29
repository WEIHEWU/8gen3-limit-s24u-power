#!/system/bin/sh
# 将 caps 与 uclamp 目标值写回内核（纯内置 read，零子进程开销）
# 支持被直接执行（sh enforce.sh [--force]）或被 watchdog source（. enforce.sh）

_STATE=/data/adb/s24u-power
_BASE=/sys/devices/system/cpu/cpufreq
_GPU_DIR=/sys/class/kgsl/kgsl-3d0/devfreq
_GPU_CLK=/sys/class/kgsl/kgsl-3d0/max_gpuclk
_FORCE=0
[ "$1" = "--force" ] && _FORCE=1

if [ -r "$_STATE/caps" ]; then
  while read -r _bn _target; do
    [ -n "$_bn" ] && [ -n "$_target" ] || continue
    if [ "$_bn" = "GPU" ]; then
      _p="$_GPU_DIR/max_freq"
      [ -w "$_p" ] || continue
      if [ "$_FORCE" = "1" ]; then
        echo "$_target" > "$_p" 2>/dev/null
        continue
      fi
      read -r _cur < "$_p" 2>/dev/null
      [ "$_cur" = "$_target" ] && continue
      # 若当前受三星温控档位压制（max_gpuclk < target 且 cur == max_gpuclk），跳过无效写入
      if [ -r "$_GPU_CLK" ]; then
        read -r _gclk < "$_GPU_CLK" 2>/dev/null
        if [ -n "$_gclk" ] && [ "$_gclk" -lt "$_target" ] 2>/dev/null && [ "$_cur" = "$_gclk" ]; then
          continue
        fi
      fi
      echo "$_target" > "$_p" 2>/dev/null
      continue
    fi

    _p="$_BASE/$_bn/scaling_max_freq"
    [ -w "$_p" ] || continue
    if [ "$_FORCE" = "1" ]; then
      echo "$_target" > "$_p" 2>/dev/null
      continue
    fi
    read -r _cur < "$_p" 2>/dev/null
    [ "$_cur" != "$_target" ] && echo "$_target" > "$_p" 2>/dev/null
  done < "$_STATE/caps"
fi

if [ -r "$_STATE/uclamp" ]; then
  while read -r _n _target; do
    [ -w "$_n" ] && [ -n "$_target" ] || continue
    if [ "$_FORCE" = "1" ]; then
      echo "$_target" > "$_n" 2>/dev/null
      continue
    fi
    read -r _cur < "$_n" 2>/dev/null
    # 内核读回格式为 40.00，去掉小数部分后比较，避免无意义重写
    [ "${_cur%%.*}" != "$_target" ] && echo "$_target" > "$_n" 2>/dev/null
  done < "$_STATE/uclamp"
fi
