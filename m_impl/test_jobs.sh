#!/bin/sh
# jobs.md에 적힌 git 명령을 문서에서 그대로 꺼내 임시 저장소에서 확인한다. 사용: sh test_jobs.sh
set -eu
DOC=$(cd "$(dirname "$0")" && pwd -P)/jobs.md
T=$(mktemp -d) || exit 1
[ -n "$T" ] && [ -d "$T" ] || exit 1
T=$(cd "$T" && pwd -P)
trap 'command rm -rf "$T"' EXIT
fail() { echo "FAIL: $1"; exit 1; }
ROOT="$T/r"; WT="$ROOT/.worktree/ABC"; JWT="$ROOT/.worktree/ABC-J1"; PATCH="$T/patch"; START=
export ROOT WT JWT PATCH
# $1이 들어 있는 코드 블록을 실행한다
run() {
  awk -v key="$1" '/^ *```/ { if (on && index(buf, key)) printf "%s", buf; on = !on; buf = ""; next } on { buf = buf $0 "\n" }' "$DOC" \
    | sed -e 's/<ID>/ABC/g' -e 's/<번호>/1/g' -e "s/<시작 커밋>/$START/g" > "$T/cmd"
  [ -s "$T/cmd" ] || fail "문서에 코드 블록이 없음: $1"
  sh -eu "$T/cmd"
}

git init -q -b main "$ROOT"; cd "$ROOT"
git config user.email t@example.com; git config user.name t
echo .worktree/ > .gitignore; echo old > gone; git add -A; git commit -qm base
git worktree add -q -b ABC "$WT" main; echo s1 > "$WT/s1"; git -C "$WT" add -A; git -C "$WT" commit -qm s1

# 일감은 main이 아니라 계획 브랜치에서 시작한다
START=$(run 'worktree add'); [ "$START" = "$(git rev-parse ABC)" ] && [ -f "$JWT/s1" ] || fail "시작 커밋"
run show-toplevel || fail "정상 일감 워크트리를 거부함"

# 새 파일, 이진 파일, 이름 바꾸기, 지시를 어기고 한 커밋까지 빠짐없이 보이고 가져온다
echo job > "$JWT/new"; printf '\000\001' > "$JWT/bin"; git -C "$JWT" add -A; git -C "$JWT" commit -qm "worker commit"
mv "$JWT/gone" "$JWT/moved"
echo mine > "$WT/mine"; echo edit >> "$WT/s1"
[ "$(run name-only | xargs)" = "bin gone moved new" ] || fail "바뀐 파일 목록"
run binary || fail "가져오기"
[ "$(cat "$WT/new" "$WT/moved" "$WT/mine" | xargs)" = "job old mine" ] && [ ! -e "$WT/gone" ] && cmp -s "$JWT/bin" "$WT/bin" || fail "가져온 내용"
[ "$(tail -1 "$WT/s1")" = edit ] || fail "메인의 변경이 바뀜"

run 'worktree remove'; [ ! -e "$JWT" ] && [ -f "$WT/new" ] || fail "정리"

# 메인이 고친 파일과 겹치면 겹치지 않는 파일까지 아무것도 바꾸지 않고 거부한다
START=$(run 'worktree add'); echo clash > "$JWT/mine"; echo ok > "$JWT/other"; run name-only > /dev/null
run binary 2> /dev/null && fail "겹치는 파일을 덮어씀"
[ "$(cat "$WT/mine")" = mine ] && [ ! -e "$WT/other" ] || fail "거부했는데 바뀜"
mv "$WT/mine" "$T/mine"; run binary || fail "겹치지 않는데 거부함"
[ "$(cat "$WT/mine" "$WT/other" | xargs)" = "clash ok" ] || fail "두 번째 일감의 내용"

# git 연결이 끊긴 폴더를 거부한다 (통과시키면 add -A가 루트의 main에서 실행된다)
command rm "$JWT/.git"; run show-toplevel && fail "끊긴 폴더를 통과시킴"
echo "test_jobs: OK"
