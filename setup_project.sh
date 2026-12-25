#!/bin/sh
# 현재 폴더에서 m_* 스킬을 쓸 수 있게 설정한다 (프로젝트마다 한 번, 다시 실행해도 된다). 사용법은 README.md.
# 있는 내용은 지우거나 바꾸지 않고, 없는 것만 만들거나 뒤에 붙인 뒤 그 파일들만 커밋한다.
set -eu
tpl=$(cd "$(dirname "$0")" && pwd -P)/project_template
files='AGENTS.md CLAUDE.md plan/README.md .gitignore'

die() { echo "중단: $1" >&2; exit 1; }
# 파일 끝에 줄바꿈이 없으면 넣는다 (마지막 줄에 이어 붙지 않게)
newline() { if [ -s "$1" ] && [ -n "$(tail -c 1 "$1")" ]; then echo >> "$1"; fi; }

# 1. 바꾸기 전에 확인
if top=$(git rev-parse --show-toplevel 2>/dev/null); then
  [ "$top" -ef . ] || die "여기는 git 저장소 $top 의 하위 폴더입니다. 그 폴더에서 실행하거나, 여기를 별도 프로젝트로 쓰려면 먼저 'git init -b main'을 실행하세요."
  [ "$(git rev-parse --git-dir)" -ef "$(git rev-parse --git-common-dir)" ] || die "여기는 워크트리입니다. 원래 저장소 폴더에서 실행하세요."
  branch=$(git symbolic-ref -q --short HEAD || echo '없음')
  [ "$branch" = main ] || die "현재 브랜치가 $branch 입니다. 스킬은 main을 기준으로 동작합니다. main으로 바꾸거나 (git switch main), 기본 브랜치의 이름을 바꾼 뒤 (git branch -m main) 다시 실행하세요."
else
  [ ! . -ef "$HOME" ] && [ ! . -ef / ] || die "홈이나 최상위 폴더입니다. 프로젝트 폴더에서 실행하세요."
  for d in */.git; do
    [ ! -e "$d" ] || die "다른 git 저장소($(dirname "$d"))가 들어 있는 폴더입니다. 프로젝트 폴더에서 실행하세요. 여기가 맞으면 먼저 'git init -b main'을 실행하세요."
  done
  git init -q -b main
  echo "git 저장소를 만들었습니다 (main)."
fi
[ ! . -ef "$tpl/.." ] || die "스킬 저장소입니다. 프로젝트 폴더에서 실행하세요."
ignored=$(git check-ignore $files || true)
[ -z "$ignored" ] || die "git 제외로 설정된 파일이 있어 커밋할 수 없습니다: $(echo $ignored)"
if git rev-parse -q --verify HEAD >/dev/null; then
  dirty=$(git status --porcelain -- $files)
  [ -z "$dirty" ] || die "아래 파일에 커밋 안 한 변경이 있습니다. 먼저 커밋한 뒤 다시 실행하세요.
$dirty"
fi

# 2. 설정 파일
if ! grep -q '^### 워크트리' AGENTS.md 2>/dev/null; then
  if [ -s AGENTS.md ]; then newline AGENTS.md; echo >> AGENTS.md; else printf '# 에이전트 지침\n\n' > AGENTS.md; fi
  cat "$tpl/common_rules.md" >> AGENTS.md
fi
# CLAUDE.md가 AGENTS.md의 링크면 이미 같은 내용이다
if [ ! CLAUDE.md -ef AGENTS.md ] && ! grep -qE '@(\./)?AGENTS\.md' CLAUDE.md 2>/dev/null; then
  if [ -s CLAUDE.md ]; then newline CLAUDE.md; echo >> CLAUDE.md; fi
  echo '@AGENTS.md' >> CLAUDE.md
fi
if [ ! -e plan/README.md ]; then
  mkdir -p plan
  cat "$tpl/plan_index.md" > plan/README.md
elif ! grep -q '^| ID |' plan/README.md; then
  echo "주의: plan/README.md가 이미 있는데 계획 표(| ID | 계획 | 상태 |)가 없습니다. 직접 추가하세요."
fi
if ! grep -qE '^/?\.worktree/?$' .gitignore 2>/dev/null; then
  newline .gitignore
  echo '.worktree/' >> .gitignore
fi

# 3. 이 파일들만 커밋
git add -- $files
if git diff --cached --quiet -- $files; then
  echo "이미 설정돼 있습니다. 바꾼 것이 없습니다."
else
  git commit -q -m 'chore: set up m_* skills' -- $files
  echo "설정하고 커밋했습니다: $(echo $(git show --format= --name-only HEAD))"
  echo "커밋 이메일: $(git log -1 --format=%ae) (공개 저장소로 쓸 것이면 개인 이메일이 아닌지 확인하세요)"
fi
if [ -n "$(git status --porcelain)" ]; then
  echo "주의: 커밋 안 한 파일이 있습니다. 계획의 워크트리에는 커밋된 파일만 보이므로, m_plan 전에 확인하고 직접 커밋하세요 (git status)."
fi
echo "이제 여기서 claude, codex, agy를 실행해 m_idea나 m_plan을 쓰면 됩니다."
