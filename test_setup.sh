#!/bin/sh
# setup_project.sh를 임시 폴더에서 확인한다. 사용: sh test_setup.sh
set -eu
S=$(cd "$(dirname "$0")" && pwd -P)
T=$(mktemp -d) || exit 1
[ -n "$T" ] && [ -d "$T" ] || exit 1
trap 'command rm -rf "$T"' EXIT
export HOME="$T" GIT_CONFIG_NOSYSTEM=1
git config --global user.email t@example.com; git config --global user.name t
fail() { echo "FAIL: $1"; cat "$T/out"; exit 1; }
setup() { sh "$S/setup_project.sh" > "$T/out" 2>&1; }
dir() { mkdir -p "$T/$1"; cd "$T/$1"; }
ALL='.gitignore AGENTS.md CLAUDE.md plan/README.md'
committed() { [ "$(echo $(git show --format= --name-only HEAD))" = "$1" ]; }

# 빈 폴더: 만들고 커밋한다. 다시 실행하면 그대로다. 만든 AGENTS.md로 m_merge 시험이 통과한다
dir new; setup || fail "빈 폴더"
committed "$ALL" && [ -z "$(git status --porcelain)" ] || fail "빈 폴더 커밋"
h=$(git rev-parse HEAD); setup || fail "재실행"
[ "$(git rev-parse HEAD)" = "$h" ] && [ -z "$(git status --porcelain)" ] || fail "재실행이 무언가 바꿈"
sh "$S/m_merge/test_merge.sh" . > "$T/out" 2>&1 || fail "만든 AGENTS.md로 test_merge"

# git이 아닌 폴더의 기존 코드는 커밋하지 않고 알린다
dir code; echo KEY=1 > .env; setup || fail "기존 코드"
committed "$ALL" && grep -q '커밋 안 한 파일' "$T/out" || fail "기존 코드를 커밋했거나 알리지 않음"

# 기존 저장소: 내용은 그대로 두고 뒤에만 붙인다. 스테이징된 다른 파일은 섞이지 않는다
dir repo; git init -q -b main; printf '# mine\nrule' > AGENTS.md; printf 'c' > CLAUDE.md; printf 'x' > .gitignore
git add .; git commit -qm base; echo a > a; git add a; setup || fail "기존 저장소"
committed "$ALL" && [ "$(git status --porcelain)" = 'A  a' ] || fail "기존 저장소 커밋"
[ -z "$(git diff HEAD~1 HEAD -- AGENTS.md CLAUDE.md .gitignore | grep '^-[^-]' | grep -vxE -- '-(rule|c|x)')" ] || fail "기존 내용이 지워짐"
[ "$(sed -n 2p AGENTS.md)" = rule ] && [ "$(head -1 CLAUDE.md)" = c ] && [ "$(head -1 .gitignore)" = x ] || fail "기존 줄이 바뀜"

# CLAUDE.md가 AGENTS.md의 링크면 자기 자신을 불러오는 줄을 넣지 않는다
dir link; echo r > AGENTS.md; ln -s AGENTS.md CLAUDE.md; setup || fail "링크"
[ -L CLAUDE.md ] && ! grep -qx '@AGENTS.md' AGENTS.md || fail "링크인 CLAUDE.md"

# 아래는 아무것도 바꾸지 않고 멈춘다
stops() { before=$(ls -A; cat AGENTS.md 2>/dev/null || true); setup && fail "$1: 멈추지 않음"; [ "$(ls -A; cat AGENTS.md 2>/dev/null || true)" = "$before" ] || fail "$1: 무언가 바꿈"; }
dir master; git init -q -b master; stops "main이 아님"
dir new/sub; stops "하위 폴더"
cd "$T"; stops "홈"
dir parent/p; git init -q; cd ..; stops "저장소들의 상위 폴더"
cd "$T/new"; git worktree add -q -b ABC .worktree/ABC; cd .worktree/ABC; stops "워크트리"
cd "$T/new"; echo edit >> AGENTS.md; stops "커밋 안 한 변경"
dir ign; git init -q -b main; echo CLAUDE.md > .gitignore; stops "git 제외된 파일"
cd "$S"
echo "test_setup: OK"
