You are cross-reviewing a feature implemented by another agent. Do NOT modify any files.

Scope: plan [{ID}], review target [{TARGET}]
- Plan: {PLAN} (goals, flow, decisions {ID}-Q*, tasks {ID}-T* (older plans call them milestones, {ID}-M*))
- Implementation note: {IMPL} (architecture, deviations from plan and why)
- Code: the files changed in {COMMIT} (see `git show --stat {COMMIT}`, or `git diff --stat {COMMIT}` if it is a range) and any code they reuse. Review the current state of those files.
- Project rules: AGENTS.md
- If the target is a stage ({ID}-S<n>), judge only that stage: its tasks, its completion state and what it must provide to the next stage (plan section 8). Items assigned to later stages are not missing. User docs belong to the last stage.
- The app version stays a development version (by default `<version>-{ID}`) until `m_merge` sets the release version. A missing release version bump is not a finding.
- If the implementation note says `기기 확인 남음`, the device check is deliberately done after this review. Its absence is not a finding; code that would fail on the device is.

Review goals:
1. Does the implementation match the plan and the decisions? List planned items that are missing, partial, or deviate. For deviations explained in the implementation note, judge whether the reason is sound.
2. Correctness bugs, with concrete failure scenarios.
3. Safety: untrusted input (downloads, file names, external text), subprocess and external CLI usage.
4. Robustness issues a real user would hit (large inputs, encodings, network failures, interruption and resume).
5. Whether the self-checks (tests) actually cover each task's completion criteria.

You may read code and run read-only commands (e.g. the self-check tests, grep). Avoid network-heavy calls.

Output - write in Korean, Markdown. Use only ASCII for symbols: no emoji, arrows, em/en dashes, curly quotes, ellipsis or middle dots (use `->`, `-`, `"`, `...`, `/` instead). Non-ASCII is fine only in Korean text and quoted data such as file names. This final message is saved as the review note:
# [{TARGET}] 교차리뷰 ({REVIEWER})
## 요약
<overall verdict, and a table of plan items vs implementation status>
## 지적사항
For each finding use an ID {TARGET}-R1, {TARGET}-R2, ... with:
- **분류**: `확실한 문제` (clear defect with an obvious fix) or `결정 필요` (needs a product/design decision)
- **심각도**: 높음/중간/낮음
- **위치**: file:line
- **내용**: what is wrong, with a concrete failure scenario
- **제안**: for 확실한 문제, the fix; for 결정 필요, 2-3 options with a recommended one marked (추천)
Order by severity. Only report real issues you verified by reading the code; no style nitpicks.
End with what you could not verify.
