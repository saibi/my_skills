# my_skills

여러 프로젝트에서 같이 쓰는 에이전트 스킬 (Claude Code, Codex, Antigravity(agy) 공용).

| 스킬 | 하는 일 |
| :--- | :--- |
| `m_idea` | 막연한 생각을 아이디어 문서로 (선택 단계) |
| `m_plan` | 요청을 계획 문서로. 작성 중에는 브랜치와 워크트리를 쓰고, 확정(및 `--review` 반영)이 끝나면 main에 병합하고 워크트리를 정리. 기기 시험처럼 오래 걸리는 확인은 중단 조건과 함께 구현의 맨 앞으로 넘김. 큰 작업이면 stage로 나누고, 따로 진행할 수 있는 부분은 일감으로 떼어 둠 |
| `m_impl` | main에 확정된 계획으로 구현용 브랜치와 워크트리를 만들어 구현하고 구현 노트 작성 (계획 이후 main 변경이 있으면 보완). 병합 전까지 앱 버전은 개발 버전(`0.1.3-ABC`). stage가 있으면 한 stage씩 커밋하고 멈춤 (`--goal`은 끝까지, `--review <에이전트>`는 stage마다 교차리뷰, `--with <에이전트>`는 일감을 외부 에이전트에 맡김). `m_impl ABC DEF GHI`처럼 ID를 여러 개 주면 순서대로 구현하고 main에 병합하며 이어 가되, 마지막 계획은 병합하지 않고 보고한 뒤 멈춤 (같은 모듈을 고쳐 차례로 해야 하는 계획용). `--merge`를 주면 ID가 하나든 여러 개든 끝까지 구현하고 마지막 계획까지 병합 (`--goal` 포함). 기기 시험이나 차례를 기다리는 동안 관계없는 일을 진행 |
| `m_review` | 지정한 에이전트로 교차리뷰하고 개선. `codex,agy,claude`처럼 여러 개를 주면 동시에 리뷰하고 모아서 반영하며, 지금 실행 중인 에이전트도 쓸 수 있음 (`m_plan`, `m_impl`의 `--review`도 같음) (구현 전이면 계획을 리뷰하고 main에 병합 후 워크트리 정리, 구현 후면 코드를 리뷰) |
| `m_merge` | 정식 버전을 정해 main에 squash 병합하고 워크트리 정리 |

여러 세션이 같은 기기나 앱을 쓸 때는 `m_impl/device.sh`로 차례를 지킨다 (규칙은 `m_impl/device.md`). 지금 누가 쓰는지는 `sh ~/.agents/skills/m_impl/device.sh list`로 본다. 끊긴 세션이 잡고 있으면 `... free <이름> <ID>`로 푼다. 재부팅하면 모두 풀린다.

## 설치 (PC마다 한 번)
저장소를 `~/.agents/skills`에 둔다. Codex와 agy는 이 폴더를 직접 읽고, Claude Code에는 링크를 만든다.
agy는 심볼릭 링크로 연결한 스킬을 인식하지 못하므로 원본이 반드시 이 위치에 있어야 한다.
```
curl -fsSL https://raw.githubusercontent.com/saibi/my_skills/main/install.sh | sh
```
같은 이름의 파일이나 스킬이 이미 있으면 덮어쓰지 않고 알린 뒤 멈춘다. 옮기고 다시 실행하면 된다.

스킬을 고쳐 push할 PC에서는 원격을 쓰기 권한이 있는 SSH 주소로 바꾼다 (`git remote set-url origin ...`).

`.claude-plugin/plugin.json`은 만들지 않는다. 있으면 Codex에서 스킬 이름이 `<플러그인>:m_plan`으로 바뀐다.

## 개선
- 어느 프로젝트에서 작업 중이든 `~/.agents/skills`의 원본을 고치고 **이 저장소에** 커밋/push한다. 고치면 이 PC의 모든 프로젝트에 바로 적용된다.
- 다른 PC에서는 `sh ~/.agents/skills/install.sh`로 업데이트한다 (새로 추가된 스킬의 링크도 만든다).
- 프로젝트마다 다른 것(경로, 명령, 파일 이름)은 스킬에 쓰지 않고 그 프로젝트의 `AGENTS.md`에 쓴다.
- `m_merge`, `m_plan`, `m_idea`의 명령이나 `m_impl`의 계획 반영/동기화 명령을 고쳤으면: `sh ~/.agents/skills/m_merge/test_merge.sh <프로젝트 폴더>`. `m_impl/jobs.md`의 명령을 고쳤으면: `sh ~/.agents/skills/m_impl/test_jobs.sh`. `m_impl/device.sh`를 고쳤으면: `sh ~/.agents/skills/m_impl/test_device.sh`. `setup_project.sh`나 `project_template/`을 고쳤으면: `sh ~/.agents/skills/test_setup.sh`

## 프로젝트에 적용 (프로젝트마다 한 번)
새 폴더든, 이미 코드가 있는 폴더든 그 안에서 실행한다. git 저장소가 아니면 만든다.
```
cd <프로젝트 폴더>
sh ~/.agents/skills/setup_project.sh
```
- `AGENTS.md`(공통 규칙), `CLAUDE.md`, `plan/README.md`(계획 표), `.gitignore`의 `.worktree/`를 준비하고 그 파일들만 커밋한다. 이미 있는 내용은 그대로 두고 없는 것만 뒤에 붙인다.
- 그 뒤 `claude`, `codex`, `agy`를 실행해 `m_idea`나 `m_plan`을 쓴다. `AGENTS.md`에 `(미정)`으로 남은 프로젝트 소개, 검증 명령, 버전 파일, 개발 버전 표시, 함께 쓰는 기기와 앱은 첫 `m_plan`이 채운다.
- 기본 브랜치는 `main`이어야 한다. 아니면 안내하고 멈춘다.
- 공통 규칙의 원본은 `project_template/`이다. 고치면 새로 적용하는 프로젝트에만 반영되고, 이미 적용한 프로젝트의 `AGENTS.md`는 따로 고친다.

스킬이 `AGENTS.md`에서 읽는 내용:

| 내용 | 쓰는 곳 |
| :--- | :--- |
| "워크트리" (`$ROOT`, `$WT` 찾기와 확인, 개인 파일 복사 여부, 루트 전용 명령) | 전부 |
| "문서 작성자 표기", "문자 규칙", "커밋" | 전부 |
| 자체 검증과 빌드 명령 | `m_impl`, `m_review`, `m_merge` |
| "프로젝트"의 `함께 쓰는 기기와 앱` (차례를 잡을 이름). 없으면 루트 폴더 이름 | `m_plan`, `m_impl`, `m_review`, `m_merge` |
| "버전 관리" (원본 버전 파일, 올리는 규칙, 개발 버전 표시). 없으면 버전 단계는 생략 | `m_plan`, `m_impl`, `m_merge` |
