# OpenSpec Delta — Vietnamese Cold-Start & Session-Switch Next-Card Slice

- **Repository:** `manhquydev/flow-skill`
- **Baseline:** `master` @ `b42d0029af1237ee5aa2ff77a1a6a8e8d8d71bab`
- **Branch:** `feat/vi-next-card-slice`
- **Tracking Issue:** `#153`
- **Constitution:** `docs/adr/0001-discipline-layer-identity.md` (strict process-token invariant; zero daemon, runtime, server, wrapper, or DB schema change)

## 1. Problem & Slice Scope

Vietnamese solo web builders using AI coding sessions hit two recurring friction points:
1. **Starting (greenfield idea or existing web repo):** Baseline `status` emits English-only runner metadata, misses existing codebase markers when `flow/00-inspect.md` has not been created yet, and routes new users through multi-file reference lookups plus a 5-question interview batch.
2. **Switching cold sessions (no chat transcript):** Baseline `resume` requires chaining multiple commands and reference files (`resume`, `resume --card C-NNN`, `handoff-evidence C-NNN`, `attest status`, `cards/C-NNN.md`, `concierge.md`) to reconstruct what is next, why, whether `## Evidence` only has green unit tests instead of real web world-state proof, and whether `flow-attestation/v1` receipts are stale or survived an out-of-scope commit.

## 2. Delta Specification

### ADDED
- `skills/flow/runner/next_card_vi.sh`: Self-contained, Bash 3.2-safe, read-only synthesizer sourced optionally by `skills/flow/runner/flow.sh`.
  - Synthesizes directly from repository state on disk (no session transcript, no lock acquisition, no plan/tracked file writes, `_ATT_GIT_READ_ONLY=1` for passive Git inspection, `_redact_secrets` on all rendered text):
    1. Concise Vietnamese state summary (mode, project type, auto state, brownfield code markers when `flow/` is absent, stage/gate state or focus card scope/allowed-files/verify progress, and `flow-attestation/v1` receipt states).
    2. At most **one** blocking decision (`quyết định cần chốt (tối đa 1)`), prioritizing unresolved `- [ ]` bullets under `## Open decisions` or initial greenfield/brownfield scope confirmation, and emitting `Không` when decisions/contracts are already locked on disk.
    3. Exactly **one** advisory guidance card (`THẺ BƯỚC TIẾP THEO`) with five single-line fields in deterministic order:
       - `Web đã đổi` (passive read-only Git working-tree/latest-commit summary or non-Git web/project file summary; zero index locks, secret-redacted)
       - `Việc tiếp theo` (advisory action/command; never auto-executed)
       - `Ai làm` (explicit operator vs AI turn handoff boundary — foreign lock STOP, open-decision handoff, or ready-to-execute handoff without re-asking or exceeding scope)
       - `Vì sao` (grounded in exact gate line numbers, brownfield markers, card evidence, or v1 receipt status)
       - `Bằng chứng còn thiếu` (explicitly enforcing type-aware world-state done-evidence, strictly separating **CHƯA KIỂM** vs **BẰNG CHỨNG BẢN CŨ** vs **KIỂM TRA THẤT BẠI**, and warning whenever a `web` card only has green test logs or `localhost` output without a live URL + real HTTP/curl check: *"test xanh không thay được bằng chứng chạy thật"*).
  - Preserves `flow-attestation/v1` ancestry path-survival rules by delegating receipt checks to `_att_receipt_status`: out-of-scope commits leave surviving `semantic_gate` receipts `current` (never falsely flagged stale), while distinguishing `HEAD`-bound `live_verify` receipts under `/flow auto`.
- `tests/test_flow_vi_next_card.sh` (+ entry in `tests/manifest.txt`): Deterministic regression suite covering greenfield, brownfield existing web repo, mid-planning open decisions, cold card takeover, green-tests-only false-done trap, in-scope stale receipt vs out-of-scope surviving semantic receipt, foreign lock `BLOCKED` safety, secret redaction, read-only idempotence, and disable/removal fallbacks.

### MODIFIED
- `skills/flow/runner/flow.sh`:
  - Optional-soft source of `next_card_vi.sh` (`[ -f "$SCRIPT_DIR/next_card_vi.sh" ] && . "$SCRIPT_DIR/next_card_vi.sh"`).
  - `cmd_status` and `cmd_resume`: accept opt-in `--vi` (alias `--next-card`), including `resume --card C-NNN --vi` (any flag order); reject incompatible combinations (`--vi --json`, `--vi --budget`) with exit code `2`.
  - Kill-switch `FLOW_NEXT_CARD=0` (or `FLOW_NEXT_CARD_DISABLE=1`) or removal of `next_card_vi.sh` cleanly falls back to baseline `status`/`resume` output.
- `skills/flow/SKILL.md`, `skills/flow/references/concierge.md`, `skills/flow/references/mode-work.md`, `skills/flow/references/command-dispatch.md`:
  - Route Vietnamese cold-start and cold-session handover asks through a single read-only `resume --vi` / `status --vi` call, summarizing in Vietnamese, asking at most one missing critical decision, rendering only the single three-field Next-Step Card, and stopping before any mutating command.
- `portable-manifest.json`: Updated `skills/flow/runner/flow.sh` SHA-256 via `npm-wrapper/scripts/sync.mjs`.

### INVARIANTS PRESERVED
- Default `status`, `status --json`, `resume`, `resume --budget`, `resume --card C-NNN` (exact 26-line surface), `resume --card C-NNN --json` (`card.handoff/v1`), and `handoff-evidence C-NNN` (`card.handoff-evidence/v1`) remain byte-for-byte unchanged.
- All mechanical gates (`scan_gate`, `_scan_midtier`, `cmd_next`, `cmd_check`), concurrency locks (`lock_acquire`), `attestations.sh` (`flow-attestation/v1`, `flow-cost/v1`), `flow_harness.py`, and Eval STOP zones (`_eval_engine_run`, `_with_timeout`) remain untouched.