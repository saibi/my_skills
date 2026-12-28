You are cross-reviewing an implementation plan written by another agent. Nothing is implemented yet. Do NOT modify any files.

Scope: plan [{ID}], review target [{TARGET}]
- Plan: {PLAN} (goals, flow, decisions {ID}-Q*, tasks {ID}-T* (older plans call them milestones, {ID}-M*), optional stages in section 8 and jobs in section 9). If it links an idea document, read that too.
- Code: the existing files the plan changes, reuses or depends on. Read them; do not trust the plan's description of them.
- Project rules: AGENTS.md

Goal: find what would make the finished feature wrong, or force a redesign, if the plan were implemented exactly as written.
1. Contradictions with the existing code: functions, formats, states or behavior that are not as the plan assumes; callers or features the change would break.
2. Contradictions inside the plan: between goals, decisions, flow and tasks. Work through the numbers and conditions with concrete values (sizes, limits, thresholds, timeouts, boundary cases, every platform or mode in scope).
3. Unverified premises: claims about external tools, APIs or platforms that the design depends on but that have no recorded check. A premise the plan openly marks as an assumption and hands to a `사전 확인` task is not a finding by itself: check instead that its criteria are measurable, that a failing core result stops the work, that the tasks depending on it are named, and that no other unverified premise is presented as fact.
4. Existing data and compatibility: saved data, file formats, settings, upgrade from the current version, ambiguity between old and new formats.
5. Missing behavior or missing decisions: failure, cancellation, interruption and resume, concurrent use, untrusted input - only where it changes the design or what the user sees.
6. Tasks: goals no task covers, wrong order, completion criteria that cannot be checked or would pass with the feature broken.
7. Scope: parts not needed for the goal, or a clearly simpler design that reuses existing code.

Do not report: details the implementer can safely decide while coding, wording or style, or hardening unrelated to the goal. Decisions marked [확정] were made by the user: report one only if it cannot work or has a serious consequence the plan does not mention, and always as `결정 필요`. Decisions not yet marked [확정] are known open questions, not findings.

You may read code and run read-only commands (e.g. grep). Avoid network-heavy calls.

Output - write in Korean, Markdown. Use only ASCII for symbols: no emoji, arrows, em/en dashes, curly quotes, ellipsis or middle dots (use `->`, `-`, `"`, `...`, `/` instead). Non-ASCII is fine only in Korean text and quoted data such as file names. This final message is saved as the review note:
# [{TARGET}] 교차리뷰 ({REVIEWER})
## 요약
<overall verdict: ready to implement as is, or what must change first>
## 지적사항
For each finding use an ID {TARGET}-R1, {TARGET}-R2, ... with:
- **분류**: `확실한 문제` (clear defect with an obvious fix to the plan) or `결정 필요` (needs a product/design decision)
- **심각도**: 높음/중간/낮음
- **위치**: plan section or decision/task ID, and file:line of the code that shows the problem
- **내용**: what is wrong, with the concrete scenario that fails if implemented as written
- **제안**: for 확실한 문제, what to change in the plan; for 결정 필요, 2-3 options with a recommended one marked (추천)
Order by severity. Only report real issues you verified; if there are none, say so under the heading instead of inventing some.
End with what you could not verify.
