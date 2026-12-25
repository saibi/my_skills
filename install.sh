#!/bin/sh
# my_skills 설치와 업데이트 (여러 번 실행해도 된다). 사용법은 README.md.
# 이미 있는 다른 파일이나 폴더는 덮어쓰지 않고 알린 뒤 멈춘다.
set -eu

main() {
  repo=https://github.com/saibi/my_skills.git
  dir="$HOME/.agents/skills"
  links="$HOME/.claude/skills"

  mkdir -p "$dir" "$links"
  cd "$dir"
  if [ ! -e .git ]; then
    git init -q -b main
    git remote add origin "$repo"
  fi
  case "$(git remote get-url origin 2>/dev/null)" in
    *saibi/my_skills | *saibi/my_skills.git) ;;
    *) echo "중단: $dir 에 다른 git 저장소가 있습니다." >&2; exit 1 ;;
  esac
  git fetch -q origin

  if git rev-parse -q --verify HEAD >/dev/null; then
    git merge --ff-only origin/main
  else
    # 같은 파일은 git이 거부하지만, 같은 이름의 폴더는 내용이 섞일 수 있어 먼저 확인한다.
    bad=
    for f in $(git ls-tree --name-only origin/main); do
      if [ -e "$f" ] || [ -L "$f" ]; then bad="$bad $f"; fi
    done
    if [ -n "$bad" ]; then
      echo "중단: $dir 에 이미 있습니다:$bad" >&2
      echo "다른 곳으로 옮긴 뒤 다시 실행하세요." >&2
      exit 1
    fi
    git checkout -q main
  fi

  # Claude Code용 링크
  bad=
  for s in m_*; do
    if [ "$links/$s" -ef "$dir/$s" ]; then continue; fi
    if [ -e "$links/$s" ] || [ -L "$links/$s" ]; then bad="$bad $s"; continue; fi
    ln -s "$dir/$s" "$links/$s"
  done
  if [ -n "$bad" ]; then
    echo "중단: $links 에 다른 것이 이미 있습니다:$bad" >&2
    echo "다른 곳으로 옮긴 뒤 다시 실행하세요." >&2
    exit 1
  fi
  echo "완료: $(git log -1 --format='%h %s')"
  echo "스킬:" m_*
}

main
