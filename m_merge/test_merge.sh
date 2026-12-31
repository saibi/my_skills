#!/bin/sh
# m_merge, m_plan, m_idea, m_impl과 AGENTS.md "워크트리"에 적힌 명령을 문서에서 그대로 꺼내 임시 저장소에서 확인한다 (WKT).
# 사용: sh test_merge.sh [프로젝트 폴더]   (AGENTS.md를 읽을 곳. 생략하면 현재 git 저장소의 루트)
set -eu
ORIG_PWD=$(pwd -P)
SELF=$(cd "$(dirname "$0")" && pwd -P)
PROJ=$(cd "${1:-$(git rev-parse --show-toplevel)}" && pwd -P)
SKILL="$SELF/SKILL.md"; RULES="$PROJ/AGENTS.md"; IDEA="$SELF/../m_idea/SKILL.md"; IMPL="$SELF/../m_impl/SKILL.md"; PLAN="$SELF/../m_plan/SKILL.md"
[ -f "$RULES" ] || { echo "FAIL: $RULES 없음 (프로젝트 폴더를 인수로 준다)"; exit 1; }
T=$(mktemp -d) || exit 1
[ -n "$T" ] && [ -d "$T" ] || exit 1
T=$(cd "$T" && pwd -P) || exit 1
trap 'command rm -rf "$T"' EXIT
fail() { echo "FAIL: $1"; exit 1; }

# 문서에서 $2가 들어 있는 코드 블록을 꺼내 <ID>, <메시지 파일>, <파일>을 안전한 환경 변수 참조로 치환한다 (WKT-R7)
block() {
  awk -v key="$2" '/^ *```/ { if (on && index(buf, key)) printf "%s", buf; on = !on; buf = ""; next } on { buf = buf $0 "\n" }' "$1" \
    | sed -e 's/<ID>/${TEST_ID}/g' -e 's|<메시지 파일>|$MSG_FILE|g' -e 's/<파일>/$IDEA_FILE/g'
}
run() {
  block "$1" "$2" > "$T/cmd"
  [ -s "$T/cmd" ] || fail "문서에 코드 블록이 없음: $2"
  ROOT="$T/r" WT="$T/r/.worktree/$3" TEST_ID="$3" IDEA_FILE="${3}_idea_x.md" MSG_FILE="${4:-$T/msg}" sh "$T/cmd" 2>&1
}
check() { run "$RULES" show-toplevel "$1"; }
merged() { run "$SKILL" "for c in" "$1"; }
ignored() { run "$SKILL" "ls-files --others --ignored" "$1"; }
squash() { echo "feat: $1 ($1)" > "${2:-$T/msg}"; run "$SKILL" commit-tree "$1" "${2:-$T/msg}"; }
plan() { git worktree add -q -b "$1" ".worktree/$1" main; echo "$1" > ".worktree/$1/$1.txt"; git -C ".worktree/$1" add -A; git -C ".worktree/$1" commit -qm "$1"; }

# WKT-R1: mktemp 실패 시 임시 디렉토리 정리 코드가 현재 작업 디렉토리를 지우지 않는다
mkdir -p "$T/r1_probe/fakebin" "$T/r1_probe/repo"
printf '#!/bin/sh\nexit 1\n' > "$T/r1_probe/fakebin/mktemp"
chmod +x "$T/r1_probe/fakebin/mktemp"
echo keep > "$T/r1_probe/repo/keep.txt"
awk '/^T=\$\(mktemp -d\)/,/^trap /' "$SELF/test_merge.sh" > "$T/r1_probe/init.sh"
(cd "$T/r1_probe/repo" && PATH="$T/r1_probe/fakebin:$PATH" sh -eu "$T/r1_probe/init.sh") >/dev/null 2>&1 && fail "mktemp 실패가 성공으로 끝남"
[ -f "$T/r1_probe/repo/keep.txt" ] || fail "mktemp 실패 시 현재 디렉토리가 삭제됨"

git init -q -b main "$T/r"; cd "$T/r"
git config user.email t@example.com; git config user.name t; git config rerere.enabled false
printf '.worktree/\npriv\n' > .gitignore; echo a > a; git add -A; git commit -qm base
plan AAA; plan BBB

# 루트의 스테이징된 변경은 보존되고 병합 커밋에 섞이지 않는다 (+ WKT-R7 공백/& 포함 메시지 경로)
mkdir -p "$T/dir with & space"
MSG_SPECIAL="$T/dir with & space/msg.txt"
echo user >> a; git add a
squash AAA "$MSG_SPECIAL" | grep -q '^NEW=' || fail "squash AAA (특수문자 경로)"
[ "$(git show --format= --name-only main)" = AAA.txt ] || fail "병합 커밋에 다른 변경이 섞임"
[ "$(git diff --cached --name-only)" = a ] || fail "루트의 스테이징 상태가 바뀜"

# 다른 계획이 먼저 병합됐으면 거부한다
before=$(git rev-parse main); squash BBB >/dev/null && fail "낡은 브랜치를 병합함"
[ "$(git rev-parse main)" = "$before" ] || fail "거부했는데 main이 움직임"

# WKT-R2: 사전 확인 이후 루트 브랜치가 바뀌면 병합을 거부하고 양쪽 브랜치를 유지한다
git -C .worktree/BBB merge -q --no-edit main
git switch -q -c side
side_before=$(git rev-parse side); main_before=$(git rev-parse main)
squash BBB >/dev/null && fail "루트가 main이 아닌데 병합함"
[ "$(git rev-parse side)" = "$side_before" ] && [ "$(git rev-parse main)" = "$main_before" ] || fail "거부했는데 브랜치가 움직임"
git switch -q main

# 루트에 겹치는 파일이 있으면 거부하고 파일을 보존한다
echo mine > BBB.txt
squash BBB >/dev/null && fail "겹치는 파일을 덮어씀"
[ "$(cat BBB.txt)" = mine ] || fail "루트 파일이 바뀜"
command rm BBB.txt; squash BBB >/dev/null || fail "squash BBB"

# 정리 전에 끊기고 main이 더 진행돼도 이미 병합된 것을 알아본다 (WKT-R4)
[ -n "$(merged AAA)" ] || fail "이미 병합된 AAA를 못 알아봄"
plan CCC; [ -z "$(merged CCC || true)" ] || fail "병합 안 된 CCC를 병합됐다고 봄"

# WKT-R4: 병합 커밋이 이미 생성된 상태에서 중단되어도 HEAD^1 비교로 main 유입 변경을 감지한다
echo from_main > from_main.txt; git add from_main.txt; git commit -qm "main change" -- from_main.txt
git -C .worktree/CCC merge -q --no-edit main
[ "$(git -C .worktree/CCC diff --name-only HEAD^1 CCC)" = from_main.txt ] || fail "병합 커밋 HEAD^1에서 main 유입 변경을 못 찾음"

# 다른 브랜치로 바뀐 워크트리, git 연결이 끊긴 폴더를 거부한다 (WKT-R1)
check CCC || fail "정상 워크트리를 거부함"
git -C .worktree/CCC switch -q -c other; check CCC && fail "다른 브랜치를 통과시킴"
git -C .worktree/CCC switch -q CCC; command rm .worktree/CCC/.git; check CCC && fail "끊긴 폴더를 통과시킴"
git worktree prune; git switch -q CCC; check CCC && fail "끊긴 폴더인데 루트의 브랜치 이름만 보고 통과시킴"
git switch -q main

# git 제외 파일이 커밋되거나 워크트리에 남아 있으면 찾아낸다 (WKT-R2, WKT-R3)
plan DDD; [ -z "$(git -C .worktree/DDD ls-files -ci --exclude-standard)" ] || fail "ls-files 오탐"
echo x > .worktree/DDD/priv
[ "$(ignored DDD)" = priv ] || fail "추적되지 않은 무시 대상 개인 파일을 못 찾음"
git -C .worktree/DDD add -f priv
[ "$(git -C .worktree/DDD ls-files -ci --exclude-standard)" = priv ] || fail "커밋된 개인 파일을 못 찾음"

# 개발 버전을 갈라진 시점의 값으로 되돌린 뒤 병합하면, main의 버전이 먼저 올라갔어도 충돌 없이 main의 값이 된다
echo 0.1.3 > ver; git add ver; git commit -qm ver -- ver
for p in VAA VBB; do plan $p; echo "0.1.3-$p" > .worktree/$p/ver; git -C .worktree/$p commit -qam dev; done
release() {
  w=.worktree/$1; base=$(git merge-base main "$1"); git show "$base:ver" > "$w/ver"; git -C "$w" commit -qam restore
  git -C "$w" merge -q --no-edit main || fail "$1: 버전 충돌"
  [ "$(cat "$w/ver")" = "$(git show main:ver)" ] || fail "$1: 병합 뒤 버전이 main과 다름"
  echo "$2" > "$w/ver"; git -C "$w" commit -qam release; squash "$1" >/dev/null || fail "squash $1"
}
release VAA 0.2.0; release VBB 0.3.0
[ "$(git show main:ver)" = 0.3.0 ] || fail "두 계획의 버전이 모두 반영되지 않음"

# m_impl의 main 반영: 먼저 병합된 계획의 코드를 가져온 뒤 구현하면, 같은 줄을 고쳐도 병합할 때 충돌하지 않는다
echo one > mod; git add mod; git commit -qm mod -- mod
plan SAA; plan SBB; w=.worktree/SBB
echo two > .worktree/SAA/mod; git -C .worktree/SAA commit -qam impl; squash SAA >/dev/null || fail "squash SAA"
run "$IMPL" "--no-commit" SBB >/dev/null || fail "main 반영"
git -C $w rev-parse -q --verify MERGE_HEAD >/dev/null || fail "main 반영이 계획을 확인하기 전에 커밋됨"
[ "$(cat $w/mod)" = two ] || fail "먼저 병합된 계획의 코드를 가져오지 못함"
git -C $w commit -q --no-edit; before=$(git rev-parse SBB)
run "$IMPL" "--no-commit" SBB >/dev/null && [ "$(git rev-parse SBB)" = "$before" ] || fail "이미 반영했는데 다시 병합함"
echo three > $w/mod; git -C $w commit -qam impl
git -C $w merge -q --no-edit main && squash SBB >/dev/null || fail "main 반영 뒤 구현한 계획의 병합"
[ "$(git show main:mod)" = three ] || fail "이어서 구현한 내용이 main에 없음"

# main이 제외를 풀고 커밋한 파일: 워크트리의 개인 파일은 미리 찾아내고, 루트의 개인 파일은 덮어쓰지 않고 거부한다
plan PAA; plan PBB; [ -z "$(run "$IMPL" "uniq -d" PBB)" ] || fail "개인 파일 오탐"
echo .worktree/ > .worktree/PAA/.gitignore; echo shared > .worktree/PAA/priv; git -C .worktree/PAA add -A; git -C .worktree/PAA commit -qm priv
echo secret > priv; squash PAA >/dev/null && fail "루트의 개인 파일을 덮어씀"
[ "$(cat priv)" = secret ] || fail "거부했는데 루트의 개인 파일이 바뀜"
command rm priv; squash PAA >/dev/null || fail "squash PAA"
echo secret > .worktree/PBB/priv
[ "$(run "$IMPL" "uniq -d" PBB)" = priv ] || fail "main 반영이 덮어쓸 개인 파일을 못 찾음"

# m_idea의 커밋은 자기 파일 둘만 넣고 루트의 다른 스테이징은 그대로 둔다 (IDA + WKT-R7)
mkdir -p idea plan; echo row > plan/README.md; git add plan; git commit -qm index -- plan/README.md
staged=$(git diff --cached); echo doc > idea/EEE_idea_x.md; echo EEE >> plan/README.md; echo "docs: add EEE idea for x" > "$MSG_SPECIAL"
run "$IDEA" "git add idea/" EEE "$MSG_SPECIAL" >/dev/null || fail "m_idea 커밋"
[ "$(git show --format= --name-only main | xargs)" = "idea/EEE_idea_x.md plan/README.md" ] || fail "m_idea 커밋에 다른 파일이 섞임"
[ -n "$staged" ] && [ "$(git diff --cached)" = "$staged" ] || fail "m_idea가 루트의 스테이징을 바꿈"
# m_plan이 main에 병합하고 워크트리를 정리한 뒤, m_impl이 최신 main에서 분기해 계획 이후 변경을 감지한다
plan_commit() {
  block "$IMPL" "PLAN_COMMIT=" > "$T/cmd"
  [ -s "$T/cmd" ] || fail "문서에 코드 블록이 없음: PLAN_COMMIT="
  printf 'echo "$PLAN_COMMIT"\n' >> "$T/cmd"
  ROOT="$T/r" WT="$T/r/.worktree/$1" TEST_ID="$1" sh "$T/cmd" 2>&1
}
merge_plan() {
  id="$1"; msg="$2"
  printf '%s\n' "$msg" > "$T/pmsg"
  run "$SKILL" commit-tree "$id" "$T/pmsg" >/dev/null || fail "plan squash $id"
  git worktree remove ".worktree/$id" && git branch -D "$id" >/dev/null
}

# R8: m_plan 변경 파일 확인 명령이 실험 파일과 rename 원본 삭제를 잡아내고, 동기화 뒤 최종 검사도 수행한다
git worktree add -q -b NAA .worktree/NAA main
mkdir -p .worktree/NAA/plan
git -C .worktree/NAA mv mod plan/NAA_plan_x.md
echo "| NAA | plan | 계획 확정 (구현 전) |" >> .worktree/NAA/plan/README.md
echo exp > .worktree/NAA/tmp_exp.py
git -C .worktree/NAA add -A && git -C .worktree/NAA commit -qm "plan NAA with rename and exp"
run "$PLAN" "merge-base main" NAA | grep -qx "tmp_exp.py" || fail "m_plan 변경 파일 확인이 실험 파일을 못 잡음"
run "$PLAN" "merge-base main" NAA | grep -qx "mod" || fail "m_plan --no-renames 확인이 rename 원본(mod)을 못 잡음"
git -C .worktree/NAA checkout main -- mod
echo "# [NAA] plan" > .worktree/NAA/plan/NAA_plan_x.md
git -C .worktree/NAA rm -q tmp_exp.py && git -C .worktree/NAA commit -qam "clean NAA plan"

# R1: 계획 작성 도중 main이 움직였으면 m_plan 8 동기화에서 BASE_MAIN..main으로 코드 변경(mod)을 감지한다
echo mid > mod; git commit -qm "main change during NAA plan" -- mod
base_main=$(git -C .worktree/NAA merge-base main NAA)
git -C .worktree/NAA merge -q --no-edit main
git -C .worktree/NAA diff --name-only "$base_main"..main | grep -qx "mod" || fail "m_plan 8 동기화에서 유입 코드 변경(mod)을 못 잡음"
# 최종 허용 파일 검사 명령(main <ID>) 검증
echo extra > .worktree/NAA/extra.txt && git -C .worktree/NAA add extra.txt && git -C .worktree/NAA commit -qm "extra"
run "$PLAN" "diff --no-renames --name-only main" NAA | grep -qx "extra.txt" || fail "m_plan 8 최종 허용 파일 검사가 extra.txt를 못 잡음"
git -C .worktree/NAA rm -q extra.txt && git -C .worktree/NAA commit -qm "remove extra"
# R11: 본문에 (NAA)가 들어가도 제목 끝이 (NAA)가 아니면 구현 커밋으로 오탐하지 않는다 (동일 트리 상태 포함)
merge_plan NAA "$(printf 'docs: add NAA plan for test\n\nrefs (NAA)')"
git log --format='%h %s' main | grep -q '(NAA)$' && fail "m_plan 커밋이 구현 커밋 패턴 (NAA)에 걸림"
git worktree add -q -b NAA .worktree/NAA main
[ -z "$(merged NAA || true)" ] || fail "동일 트리 상태에서 본문 (NAA) 계획 커밋을 이미 병합된 구현으로 오탐함"

# 두 번째 계획 NBB도 main에 병합하고 워크트리 정리
git worktree add -q -b NBB .worktree/NBB main
echo "# [NBB] plan" > .worktree/NBB/plan/NBB_plan_x.md
echo "| NBB | plan | 계획 확정 (구현 전) |" >> .worktree/NBB/plan/README.md
git -C .worktree/NBB add -A && git -C .worktree/NBB commit -qm "plan NBB"
merge_plan NBB "docs: add NBB plan for test"
nbb_plan_sha=$(git rev-parse main)

# NAA를 구현해 병합 (main이 전진함)
git -C .worktree/NAA merge -q --no-edit main
echo four > .worktree/NAA/mod; git -C .worktree/NAA commit -qam "impl NAA"
squash NAA >/dev/null || fail "squash NAA impl"
git worktree remove .worktree/NAA && git branch -D NAA >/dev/null

# R2, R5: NBB를 최신 main에서 새로 분기 -> main 기준 PLAN_COMMIT..main으로 mod 변경 감지 -> 보완 커밋 뒤 HEAD!=main -> 이후 main이 더 움직이면 경로 B로 진입
git worktree add -q -b NBB .worktree/NBB main
pc=$(plan_commit NBB)
[ "$pc" = "$nbb_plan_sha" ] || fail "NBB의 PLAN_COMMIT이 계획 병합 커밋과 다름 ($pc != $nbb_plan_sha)"
git -C .worktree/NBB diff --name-only "$pc"..main | grep -qx "mod" || fail "PLAN_COMMIT..main에서 NAA의 mod 변경을 못 찾음"
echo "sync with NAA" >> .worktree/NBB/plan/NBB_plan_x.md
git -C .worktree/NBB commit -qam "sync NBB plan"
[ "$(git -C .worktree/NBB rev-parse HEAD)" != "$(git -C .worktree/NBB rev-parse main)" ] || fail "보완 커밋 뒤 HEAD가 main과 같음"
echo five > mod; git commit -qm "main change after NBB sync" -- mod
run "$IMPL" "--no-commit" NBB >/dev/null || fail "보완 커밋 뒤 추가 main 변경에 경로 B가 동작하지 않음"
git -C .worktree/NBB rev-parse -q --verify MERGE_HEAD >/dev/null || fail "경로 B가 --no-commit으로 멈추지 않음"
[ "$(cat .worktree/NBB/mod)" = five ] || fail "경로 B가 새 main 변경(five)을 가져오지 못함"
git -C .worktree/NBB commit -q --no-edit
git worktree remove .worktree/NBB && git branch -D NBB >/dev/null

# R6, R7: m_plan 8 충돌 중단 복구(MERGE_HEAD) 및 병합 직후 정리 전 중단(diff --quiet main <ID>) + 단독 계획 리뷰 PLAN_COMMIT
git worktree add -q -b NCC .worktree/NCC main
echo "# [NCC] plan" > .worktree/NCC/plan/NCC_plan_x.md
echo "| NCC | plan | 계획 확정 (구현 전) |" >> .worktree/NCC/plan/README.md
git -C .worktree/NCC add -A && git -C .worktree/NCC commit -qm "plan NCC"
echo "| OTH | other | 계획 확정 (구현 전) |" >> plan/README.md
git commit -qm "other plan row" -- plan/README.md
git -C .worktree/NCC merge -q --no-edit main 2>/dev/null && fail "plan/README.md 충돌이 발생하지 않음"
git -C .worktree/NCC merge-base --is-ancestor MERGE_HEAD main || fail "중단된 m_plan 8의 MERGE_HEAD가 main 조상이 아님"
printf '%s\n%s\n' "$(git show main:plan/README.md)" "| NCC | plan | 계획 확정 (구현 전) |" > .worktree/NCC/plan/README.md
git -C .worktree/NCC add plan/README.md && git -C .worktree/NCC commit -q --no-edit
echo "docs: add NCC plan for test" > "$T/pmsg"
run "$SKILL" commit-tree NCC "$T/pmsg" >/dev/null || fail "plan squash NCC"
git -C .worktree/NCC diff --quiet main NCC || fail "병합 직후 정리 전 중단 상태에서 diff --quiet main NCC가 실패함"
git worktree remove .worktree/NCC && git branch -D NCC >/dev/null

echo six > mod; git commit -qm "other main change before review" -- mod
git worktree add -q -b NCC .worktree/NCC main
mkdir -p .worktree/NCC/review
echo "# [NCC] refine" > .worktree/NCC/review/NCC_refine_x.md
git -C .worktree/NCC add -A && git -C .worktree/NCC commit -qm "review NCC"
merge_plan NCC "docs: review NCC plan"
ncc_review_sha=$(git rev-parse main)
git worktree add -q -b NCC .worktree/NCC main
[ "$(plan_commit NCC)" = "$ncc_review_sha" ] || fail "단독 계획 리뷰 뒤 PLAN_COMMIT이 리뷰 커밋을 가리키지 않음"
git worktree remove .worktree/NCC && git branch -D NCC >/dev/null

cd "$ORIG_PWD"
echo "test_merge: OK"
