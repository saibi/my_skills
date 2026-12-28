#!/bin/sh
# 여러 세션이 함께 쓰는 기기나 앱의 차례를 지킨다. 규칙은 device.md, 시험은 test_device.sh.
#   take <이름> <ID> <예상 분> [할 일]  비어 있으면 잡는다. 이미 내 것이면 시간과 할 일을 고친다
#   wait <이름> <ID> <예상 분> [할 일]  차례가 될 때까지 기다렸다가 잡는다 (백그라운드로 실행한다)
#   free <이름> <ID>                    놓는다
#   list                                잡은 세션과 기다리는 세션
# 종료 코드: 0 잡음/놓음, 1 못 잡음 (이유를 출력), 2 잘못 씀
# 잠금은 "ID|시작|분|할 일"을 가리키는 심볼릭 링크다. 만들기가 원자적이라 동시에 잡아도 하나만 성공한다.
set -eu
D=${M_DEVICE_DIR:-/tmp/m_device-$(id -u)}
mkdir -p -m 700 "$D" && [ -O "$D" ] || { echo "$D 를 쓸 수 없음" >&2; exit 2; }
usage() { sed -n '2,7s/^# *//p' "$0" >&2; exit 2; }

# 잠금 내용 $1을 owner, start, min, note로 나눈다
parse() {
  IFS='|' read -r owner start min note <<EOF
$1
EOF
  age=$((($(date +%s) - start) / 60))
}
show() { parse "$1"; echo "$owner (${age}분째, 예정 ${min}분) $note"; }
# 2분 넘게 소식이 없는 대기는 끊긴 것이다
waiting() { find "$Q" -type f -mmin +2 -delete 2>/dev/null || true; ls "$Q" 2>/dev/null || true; }
try() {
  cur=$(readlink "$L" || true)
  if [ "${cur%%|*}" = "$id" ]; then
    ln -s "$info" "$L.$$" && mv -f "$L.$$" "$L"
  else
    first=$(waiting | head -1)
    [ -z "$cur" ] && { [ -z "$first" ] || [ "${first#*-}" = "$id" ]; } && ln -s "$info" "$L" 2>/dev/null
  fi
}

cmd=${1:-}
if [ "$cmd" = list ]; then
  for Q in "$D"/*.q; do
    [ -d "$Q" ] || continue
    name=$(basename "$Q" .q); cur=$(readlink "$D/$name.lock" || true)
    w=$(waiting | sed 's/^[0-9]*-//' | xargs)
    [ -z "$cur$w" ] || echo "$name: $([ -z "$cur" ] && echo 비어 있음 || show "$cur")${w:+ / 기다림: $w}"
  done
  exit 0
fi

name=${2:-}; id=${3:-}
case $name in '' | -* | .* | */*) usage ;; esac
case $id in '' | *[!A-Za-z0-9_-]*) usage ;; esac
L="$D/$name.lock"; Q="$D/$name.q"; mkdir -p "$Q"
if [ "$cmd" != free ]; then
  case ${4:-} in '' | *[!0-9]*) usage ;; esac
  info="$id|$(date +%s)|$4|$(printf %s "${5:-}" | tr '\n' ' ' | cut -c1-80)"
fi

case $cmd in
  take)
    if try; then echo "잡음: $name"; exit 0; fi
    cur=$(readlink "$L" || true)
    echo "못 잡음: $([ -z "$cur" ] && echo "먼저 기다리는 세션이 있음 ($(waiting | sed 's/^[0-9]*-//' | xargs))" || show "$cur")"
    exit 1 ;;
  wait)
    me="$Q/$(date +%s)-$id"
    trap 'rm -f "$me"' EXIT; trap 'exit 1' HUP INT TERM
    while :; do
      touch "$me"
      info="$id|$(date +%s)|${info#*|*|}"
      if try; then echo "잡음: $name"; exit 0; fi
      cur=$(readlink "$L" || true)
      if [ -n "$cur" ]; then
        parse "$cur"
        case $note in "사용자 확인"*) echo "사용자가 확인할 앱이 있음: $(show "$cur")"; exit 1 ;; esac
        if [ "$age" -gt $((min + 10)) ]; then echo "예정 시간이 지남: $(show "$cur")"; exit 1; fi
      fi
      sleep "${M_DEVICE_POLL:-10}"
    done ;;
  free)
    cur=$(readlink "$L" || true)
    if [ -z "$cur" ]; then echo "이미 비어 있음: $name"; exit 0; fi
    if [ "${cur%%|*}" != "$id" ]; then echo "$id 의 것이 아님: $(show "$cur")"; exit 1; fi
    rm -f "$L"
    w=$(waiting | sed 's/^[0-9]*-//' | xargs); echo "놓음: $name${w:+ (다음: $w)}" ;;
  *) usage ;;
esac
