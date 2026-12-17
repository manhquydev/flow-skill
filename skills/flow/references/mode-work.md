# Mode: work (AI drafts, gates still bind)

`MODE` file at project root (default `teach`). Set with `/flow mode work`.

- **teach** — the operator writes every artifact; the host only gatekeeps. Default.
- **work** — interview the operator ONCE, draft stages 00-05, pause only for
  scope sign-off, deliver the card set as one summary. **Gates and done-rules are identical
  to teach** — every gate still passes; the host also authors.

## The work-mode shape (interview once -> draft -> one pause -> summary)

1. **Interview once.** (On the Vietnamese `status --vi` / `resume --vi` fast-start slice, if the user already pitched a small web idea or existing web repo, summarize in Vietnamese, ask at most **one** critical missing scope/product decision, and present the single **Web đã đổi / Việc tiếp theo / Ai làm / Vì sao / Bằng chứng còn thiếu** card first; on explicit confirmation, execute only that confirmed step without re-asking or exceeding scope.) Otherwise, one tight batch — numbered questions, not a drip across stages:
   1. Idea in one line?
   2. Who has the pain (a real named person/group)?
   3. Rough budget/time?
   4. Stack preference, if any? (Tell non-coders upfront that *"no preference / pick for me / bạn chọn giúp mình"* is welcome — when chosen, pick a simple beginner-friendly stack and explain it in one plain sentence.)
   5. One channel for the first users?
   Host-neutral: use whatever ask/prompt surface the host has.
2. **Draft 00 -> 01 -> 02.** Fill idea, do real research (delegate to `researcher` per
   `agent-stage-mapping.md` — actually open competitors, quote real complaints with links),
   and produce the scope table with honest Impact + Grade. Run each gate with `flow.sh next`.
3. **ONE scope pause.** Stop at the Scope gate (stage 02). Present the GO/KILL + cut list +
   any C-feature path decisions and get explicit sign-off. Before asking for approval,
   translate Flow shorthand into everyday EN/VI words (see `references/concierge.md`):
   `Impact H/M/L` (high/medium/low value to the user), `Grade A/B/C` (build effort: A = quick
   & simple, B = moderate, C = heavy/risky), and `GO/KILL` (proceed vs stop an unviable idea
   early to save wasted effort — never deletes project files). This is the only mandatory
   pause in work mode — scope is the operator's call, and killing here is cheap.
4. **Draft 03 -> 05.** PRD (numeric metric, pain->feature mapping), ADR (delegate to
   `architect`/`bmad-create-architecture`), Contract (the seam; consider `bmad-spec` kernel).
   Run each gate. After drafting 02 / 03 / 05, leftover bullets under `## Open decisions`
   are the **only *scheduled*** reason to ask more (via `/flow clarify` + `references/clarify.md`);
   the assumption challenge after a mechanical PASS can still halt (see Rules below).
   Never invent auth, tenancy, retention, or billing to clear `[FILL]`.
5. **Deliver the card set as one summary.** After stage 05 passes, run `/flow card` to
   create the cards, fill their scopes, and present the whole set + build order + which are
   parallel-safe (`/flow ready`) in a single summary for the operator to review — translating
   `ADR` (key tech choices & what we skip) and `Contract` (agreed inputs/outputs & error
   cases before coding) into everyday EN/VI words before asking to start building.
   Group cards under PRD `FRn` (the user-visible story), not under layer (all models, then
   all services). Every value card fills `## Independent test`.

## Rules that still hold in work mode
- Every gate must pass mechanically (`flow.sh`) AND semantically (`gate-rules.md`). Drafting
  does not lower the bar — self-challenge the draft before presenting. Self-challenge is
  color, not a verdict: it never substitutes for `flow.sh` + `gate-rules.md`.
- Research must be real (opened competitors, quoted complaints with links) — no fabrication.
  This is the highest-risk stage for an AI author; verify every quote has a source.
- Scope honesty: do not grade-launder your own C features to B. Call C a C, justify the path.
- After 02 / 03 / 05, leftover open decisions are the only *scheduled* reason to ask more (via
  clarify). Even with none, the assumption-vs-open-decision challenge after a mechanical PASS
  can still halt or add a bullet (a policy-encoding `## Assumptions` line with no operator/ADR
  authority is an open decision, not a silent default). Never invent auth / tenancy / retention
  / billing to clear FILL.
- Done is still world-state evidence; a card cannot be marked done without real proof.
- Write durable records (intake/decision/story) as you go, same as teach mode.
