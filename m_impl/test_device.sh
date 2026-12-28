#!/bin/sh
# device.sh를 임시 폴더에서 확인한다. 사용: sh test_device.sh
set -eu
X=$(cd "$(dirname "$0")" && pwd -P)/device.sh
T=$(mktemp -d) || exit 1
[ -n "$T" ] && [ -d "$T" ] || exit 1
trap 'kill $(jobs -p) 2>/dev/null || true; command rm -rf "$T"' EXIT
export M_DEVICE_DIR="$T/d" M_DEVICE_POLL=0.2
fail() { echo "FAIL: $1"; exit 1; }
d() { sh "$X" "$@"; }
until_ok() { i=0; until "$@"; do i=$((i + 1)); [ $i -lt 50 ] || return 1; sleep 0.1; done; }
# 잠금의 시작 시각을 $2분 전으로 바꾼다
old() { l="$T/d/$1.lock"; v=$(readlink "$l"); s=$(echo "$v" | cut -d'|' -f2); rm "$l"; ln -s "$(echo "$v" | sed "s/|$s|/|$((s - $2 * 60))|/")" "$l"; }

# 동시에 잡으면 정확히 하나만 성공한다 (두 세션이 함께 "비었음"을 보는 경우)
for r in 1 2 3 4 5; do
  for i in 1 2 3 4 5 6 7 8 9 10; do (d take race$r "S$i" 5 && echo "S$i" >> "$T/won$r") > /dev/null 2>&1 & done; wait
  [ "$(wc -l < "$T/won$r" | xargs)" = 1 ] || fail "동시에 잡은 세션이 하나가 아님"
  d list | grep -q "race$r: $(cat "$T/won$r") " || fail "성공한 세션과 기록이 다름"
done

# 남의 것은 잡지도 놓지도 못하고, 내 것은 시간과 할 일을 고친다
d take pad AAA 30 "설치 | 측정" > /dev/null || fail "빈 기기를 못 잡음"
d take pad BBB 5 > "$T/out" && fail "남의 기기를 잡음"; grep -q 'AAA.*예정 30분.*설치 | 측정' "$T/out" || fail "누가 쓰는지 알리지 않음"
d free pad BBB > /dev/null && fail "남의 기기를 놓음"
d take pad AAA 60 "더 씀" > /dev/null && d list | grep -q 'pad: AAA.*예정 60분.*더 씀' || fail "내 잠금을 고치지 못함"
d take phone BBB 5 > /dev/null || fail "다른 기기까지 막힘"

# 먼저 기다린 세션이 먼저 잡는다. 기다리는 세션이 있으면 놓자마자 다시 잡을 수 없다
d wait pad BBB 5 > "$T/b" & until_ok sh -c "sh '$X' list | grep -q '기다림: BBB'" || fail "기다림이 보이지 않음"
sleep 1.1; d wait pad CCC 5 > "$T/c" & until_ok sh -c "sh '$X' list | grep -q '기다림: BBB CCC'" || fail "기다리는 차례"
d free pad AAA | grep -q '다음: BBB' || fail "다음 차례를 알리지 않음"
d take pad AAA 5 > /dev/null && fail "기다리는 세션을 앞지름"
until_ok grep -q 잡음 "$T/b" || fail "차례가 됐는데 못 잡음"; [ ! -s "$T/c" ] || fail "뒤 차례가 먼저 끝남"
d free pad BBB > /dev/null; until_ok grep -q 잡음 "$T/c" || fail "두 번째 차례"; d free pad CCC > /dev/null; wait

# 끊긴 대기는 차례를 막지 않는다
touch -t 202001010000 "$T/d/pad.q/1-DEAD"; d take pad AAA 5 > /dev/null || fail "끊긴 대기가 막음"

# 예정 시간이 한참 지났거나 사용자가 확인할 앱이 있으면 끝없이 기다리지 않고 알린다
old pad 14; d wait pad BBB 5 > "$T/b" & sleep 0.6; [ ! -s "$T/b" ] || fail "여유 시간 안에 포기함"
old pad 2; wait $! && fail "지난 잠금을 잡음"; grep -q '예정 시간이 지남: AAA' "$T/b" || fail "예정 시간이 지난 것을 알리지 않음"
d take pad AAA 30 "사용자 확인: 1.0-AAA" > /dev/null; d wait pad BBB 5 > "$T/b" && fail "사용자가 확인할 앱을 덮음"
grep -q '사용자가 확인할 앱이 있음: AAA' "$T/b" || fail "사용자 확인을 알리지 않음"
[ -z "$(ls "$T/d/pad.q")" ] || fail "대기 기록이 남음"

# 잘못 쓴 인수
for a in "take pad" "take ../x AAA 5" "take pad A|B 5" "take pad AAA x" "bogus pad AAA 5" ""; do
  rc=0; d $a > /dev/null 2>&1 || rc=$?; [ $rc = 2 ] || fail "잘못된 인수를 받음: $a"
done
echo "test_device: OK"
