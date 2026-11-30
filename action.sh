#!/system/bin/sh
# 模块卡片【操作】按钮：一键循环切换档位（纯中文直观面板）
# 循环顺序：日常流畅档 -> 均衡省电档 -> 极限省电档 -> 日常流畅档

MODDIR=${0%/*}
STATE=${STATE:-/data/adb/s24u-power}

read -r cur < "$STATE/profile" 2>/dev/null
case "$cur" in
  smooth)
    next=eco
    cur_cn="均衡省电档"
    next_cn="极限省电档"
    m1="  " ; t1=""
    m2="▶ " ; t2="  [当前生效]"
    m3="  " ; t3=""
    ;;
  eco)
    next=powersave
    cur_cn="极限省电档"
    next_cn="日常流畅档"
    m1="  " ; t1=""
    m2="  " ; t2=""
    m3="▶ " ; t3="  [当前生效]"
    ;;
  *)
    next=smooth
    cur_cn="日常流畅档"
    next_cn="均衡省电档"
    m1="▶ " ; t1="  [当前生效]"
    m2="  " ; t2=""
    m3="  " ; t3=""
    ;;
esac

if [ -z "$SKIP_APPLY" ]; then
  sh "$MODDIR/apply.sh" "$next" >/dev/null 2>&1
fi

fmt_ghz() {
  _v=$(( ($1 + 5000) / 10000 ))
  _i=$(( _v / 100 ))
  _d=$(( _v % 100 ))
  [ "$_d" -lt 10 ] && _d="0$_d"
  echo "${_i}.${_d}"
}

fmt_mhz() {
  echo "$(( $1 / 1000000 ))"
}

get_cap() {
  _key=$1
  if [ -r "$STATE/caps" ]; then
    while read -r _k _val; do
      if [ "$_k" = "$_key" ]; then
        echo "$_val"
        return 0
      fi
    done < "$STATE/caps"
  fi
}

echo "=============================="
echo " ✅ 当前模式：【${cur_cn}】"
echo "=============================="
echo ""
echo "【三档区别（点“操作”循环切档）】"
echo ""
echo "${m1}1. 日常流畅档${t1}"
echo "  120Hz丝滑跟手，削减发热峰值，"
echo "  管住后台偷电（日常主力推荐）"
echo ""
echo "${m2}2. 均衡省电档${t2}"
echo "  深度省电更清凉，保持120Hz高刷"
echo "  （适合外出长续航/刷视频/导航）"
echo ""
echo "${m3}3. 极限省电档${t3}"
echo "  大幅压低性能，优先保住电量"
echo "  （适合低电量应急，大型应用变慢）"
echo ""
echo "------------------------------"
echo "【当前硬件限制状态】"

if [ -r "$STATE/clusters" ]; then
  while read -r _role _bn _hw; do
    _cap=$(get_cap "$_bn")
    [ -n "$_cap" ] || continue
    case "$_role" in
      prime)  _name="超大核" ;;
      big)    _name="主大核" ;;
      mid)    _name="次大核" ;;
      *)      _name="小核心" ;;
    esac
    _cap_g=$(fmt_ghz "$_cap")
    _hw_g=$(fmt_ghz "$_hw")
    echo "• ${_name}：最高 ${_cap_g} GHz (原厂${_hw_g}G)"
  done < "$STATE/clusters"
fi

_gpu_cap=$(get_cap "GPU")
if [ -n "$_gpu_cap" ]; then
  read -r _gpu_hw < "$STATE/gpu.bak" 2>/dev/null
  [ -n "$_gpu_hw" ] || _gpu_hw=1000000000
  _gpu_m=$(fmt_mhz "$_gpu_cap")
  _gpu_hw_m=$(fmt_mhz "$_gpu_hw")
  echo "• 显  卡：最高 ${_gpu_m} MHz (原厂${_gpu_hw_m}M)"
fi

echo "• 前  台：100% 满血运行不限制"

_bg_cap=""
if [ -r "$STATE/uclamp" ]; then
  while read -r _node _val; do
    case "$_node" in
      */background/cpu.uclamp.max) _bg_cap="$_val" ;;
    esac
  done < "$STATE/uclamp"
fi
[ -n "$_bg_cap" ] && echo "• 后  台：限制在 ${_bg_cap}% 算力以内"

echo "------------------------------"
echo "💡 再点一次切换至：${next_cn}"
