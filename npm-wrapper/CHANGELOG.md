# Changelog

All notable changes to `@manhquy/flow-skill`. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning: [SemVer](https://semver.org/).

## [1.1.0] - 2026-12-19

- Bundled skill updated to `1.1.0`: read-only `card.handoff/v1` evidence envelope (#119, #140), `ready.report` schema pinning (#114), `verify-command` SHA-256 hash receipts and harness v16 metadata rollup (#112, #138), `flow-cost/v1` cost receipts (#115, #137), macOS/XNU verify-timeout `EPERM` handling (#145), fail-closed attestation Git read-error handling, `flow auto` risk-fingerprint validation, and `live_verify` `.attempt`/receipt preservation (#144, #150, #160, PRs #148, #157, #159, #162), single-line receipt status/warning output (#146, #147), and OpenCode/resume documentation (#141, #142).
- Release & CI hardening: offline pre-publish and strict live post-publish 6-axis coherence gates (#125), cross-OS partitioned release consumer checks (#133), and re-pinned runner SHA-256 manifest hash.

## [1.0.1] - 2026-11-10

- Bundled skill updated to 1.0.1: eval-grader isolation (live batches judge from a frozen snapshot of grader inputs; mid-batch grader-input changes abort loudly) and runner hash re-pinned after the merge.

## [1.0.0] - 2026-10-25

- Adopt one shared SemVer for the skill product and npm installer. npm advances from 0.8.0 to 1.0.0; the skill is already 1.0.0.
- Breaking for upgrades from 0.7.x: Python 3 is required, `FLOW_HARNESS_DISABLE` refuses product operations, and the graph executor owns `/flow next` ordering. See the [v1 migration guide](../docs/migration-v1.md). This alignment leaves the already-published skill v1.0.0 unchanged; npm 1.0.0 was published on 2026-10-25 and is the current `latest` package.

## [0.8.0] - 2026-10-24 — skill v1.0.0 (published)
- **Bundled skill:** Published on npm 2026-10-24 with the v1.0.0 breaking behavior: Python 3 required for product operations, graph executor owns `/flow next` ordering, and `FLOW_HARNESS_DISABLE` refuses product operations. Installer CLI surface is unchanged. See root `CHANGELOG.md` 1.0.0 and `docs/migration-v1.md`.
- Rollback: reinstalling this package does not undo database changes; restore only from a named verified pre-migration backup.

## [0.7.16] - 2026-10-22 — ships skill v0.34.9 (published)
- **Bundled skill:** Includes additive `flow rules agents-md` safe preview/write targeting and static doctor remedy hints in human and JSON diagnostics; existing-file/symlink refusal and diagnostic outcomes remain unchanged.
- **Compatibility:** Backwards-compatible patch with synchronized dual-axis metadata; no installer scope or security/service-rights expansion. Published on npm 2026-10-22.
- **Published pair verified:** The npm `0.7.16` tarball's 133 bundled Flow skill files match the GitHub `v0.34.9` tag at commit `9ccda18d3da36b635d6d2f2a5b5096bfcb669e64`; see the [migration guide](../docs/migration-v1.md).

## [0.7.15] - 2026-10-22 — ships skill v0.34.8 (published)
- **Bundled skill:** Includes terminal retro guidance and additive Codex/Gemini project Agent Skills discovery/rules targeting, with the canonical project-bundle prerequisite; no claim of live Codex/Gemini activation or expanded npm installer project scope.
- **Release guidance:** Includes aligned release preparation/preflight guidance and synchronized dual-axis metadata. Backwards-compatible; no security or service-rights expansion. Published on npm 2026-10-22.

## [0.7.14] - 2026-10-21 — ships skill v0.34.7 (stable / latest)
- **Skill Product v0.34.7 Parity:** Ships the brownfield status guidance fix: `/flow status` now directs users to `/flow assess` (not `/flow next`) while a brownfield assessment gate is dirty; the mechanical gate still blocks planning until the assessment is clean.

## [0.7.13] - 2026-10-20 — ships skill v0.34.6 (stable / latest)
- **Skill Product v0.34.6 Parity:** Ships the brownfield next-guard fix: a dirty `00-inspect` with a failing gate blocks `next` before `00-idea` creation and preserves `FLOW_LAST_GATE_FAIL` attribution.
- **Docs:** Clarify the Codex first-run `$flow` trigger versus slash `/flow` commands in EN/VI.

## [0.7.12] - 2026-10-19 — ships skill v0.34.5 (stable / latest)
- **Skill Product v0.34.5 Parity:** Ships skill product v0.34.5 with closed `gate.report` JSON envelopes, `debt --json` reporting, Stage 05 dependency-seam ledger, root discovery / ancestor adoption UX, and clone-local `.git/info/exclude` telemetry hygiene.
- **Telemetry Hygiene & Path Handling:** Scoped ignore prefix escaping for nested roots and MSYS2 path handling on Windows.
- **Unattended Release Pipeline:** Automated `workflow_dispatch` release publisher with fail-closed eligibility gates, exact SHA and CI run verification, single-pack artifact provenance verification, and clean-environment smoke validation.

## [0.7.11] - 2026-10-16 — ships skill v0.34.4 (stable / latest)
- **Skill Product v0.34.4 Parity:** Ships skill v0.34.4 with `flow ready --json` machine envelope for host orchestrators and `flow auto --parallel` advisory wave policy.

## [0.7.10] - 2026-10-15 — ships skill v0.34.2 (stable / latest)
- **Skill Product v0.34.2 Parity:** Ships skill v0.34.2 with 21-harness market research and unified release automation tooling.

## [0.7.9] - 2026-10-15 — ships skill v0.34.2 (stable / latest)

- **Skill Product v0.34.2 Parity:** Ships skill product v0.34.2 with expanded 21-harness market research, release coherence tooling, and documentation hardening.
- **Automated Release Coherence:** Upgraded installer packaging synchronization, enforced mandatory bilingual README validation, and eliminated release drift.

## [0.7.8] - 2026-10-14 — ships skill v0.34.1 (stable / latest)

### Added
- **`omp` install target:** explicit `--target omp` installs the skill to `~/.omp/agent/skills/flow` (created on demand, same as explicit codex/claude); autodetection requires the genuine skills dir `~/.omp/agent/skills` — bare `~/.omp` (logs/cache/run state) never triggers detection, mirroring the cursor/antigravity bare-dir guards. Project scope unchanged (`claude` only; `--project -t omp` exits 2). OMP has its own post-install restart/reload hint. Marker and destination verified against a live OMP host (`~/.omp/agent/skills` is the real skills home; `~/.omp/skills` does not exist).

### Changed
- **Transactional ownership installer (npm channel):** upgrades no longer delete managed subdirectories before copying. Every install/update is a transaction: strict input validation (disjoint source/dest, no ancestor/dest/source symlinks, no special files) → read-only ownership survey against the previous `manifest-hashes.json` receipt (user-modified owned files abort with an explicit conflict list before anything is touched; receipt/root mismatches refuse; legacy unreceipted destinations collide-refuse on differing bytes) → staged candidate preserving all user-created files (inside managed dirs too) and pruning only unmodified retired files → rename-only backup, rename-promote, promoted-tree verification against the staged expectation, backup removal only after verification. Promotion/verification failure restores the original; a failed restore keeps the backup and reports `recoveryPath` (structured field in `install:done` JSONL and a human recovery line). The installed receipt is always freshly generated from the staged bytes and owns only new source files — preserved customs are never pruned by future upgrades. No `--force` exists; guarantees hold for returned failures (no crash/kill atomicity). `CLEANUP_SUBDIRS` and the `cleanupSubdirs` parameter were removed (clean cutover).

## [0.7.7] — 2026-10-12 — ships skill v0.34.0 (stable / latest)

Feature, stability, and brand parity release. Ships skill product **v0.34.0** with PIN v1 status/resume contract, runner concurrency lock guard, C1–C7 runner wave integrity checks, theme-aware brand headers, UX and copy refresh, and cross-platform CI hardening. Note that while the `website/` subtree does not ship to npm, this release aligns the installer with the upgraded docs, gates elevation, and developer-tool UX. Installer CLI contract unchanged. Publishes to dist-tag **`latest`**.

### Added
- **Skill product v0.34.0:**
  - PIN v1 status/resume contract: exact STOP body excerpts reprinted after `NEXT_VERB` on status/resume so compact hosts recover `FLOW_FORCE`, `HALT`, and hollow-done rules (`pin-v1.txt`).
  - AgentKit (`ak:*`) aliases mapped across references.
  - C5 runner integrity check: pack-time SHA-256 in `portable-manifest.json` and bundled `manifest-hashes.json` receipt, verified via `flow doctor`.
- **Brand & documentation:**
  - Theme-aware brand header lockups across docs and wrappers.
  - Aligned installer documentation with website developer-tool UX and natural bilingual copy refresh.

### Fixed
- **Runner concurrency lock:** Atomic `set -C` lock claim guard in `flow.sh` and `attestations.sh` to prevent `mkdir` race condition (#26).
- **Cross-platform CI hardening:** Normalized harness `_db.py` path for Windows MSYS, fixed i18n CRLF test handling on Windows Git (#24), and expanded Windows CI bash-suite timeout to 60m (#27).

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/`.
- Install: **`npx @manhquy/flow-skill@latest`**.

## [0.7.6] — 2026-10-12 — ships skill v0.34.0 (stable / latest)

Patch release. Fixes broken brand logo image links on npm package page. Ships skill product **v0.34.0**. Installer CLI contract unchanged. Publishes to dist-tag **`latest`**.

### Fixed
- **Brand logo in package README:** Use absolute raw GitHub URLs (`https://raw.githubusercontent.com/...`) for light and dark theme brand lockup images in `npm-wrapper/README.md` and `npm-wrapper/README_VN.md`. Fixes 404 broken image on npmjs.com caused by relative path evaluation against GitHub blob URLs (#29).


## [0.7.5] — 2026-10-12 — ships skill v0.34.0 (stable / latest)

Feature and stability release. Ships skill product **v0.34.0** with PIN v1 status/resume contract, runner concurrency lock guard, C1–C7 runner wave integrity checks, theme-aware brand headers, and cross-platform CI hardening. Installer CLI contract unchanged. Publishes to dist-tag **`latest`**.

### Added
- **Skill product v0.34.0:**
  - PIN v1 status/resume contract: exact STOP body excerpts reprinted after `NEXT_VERB` on status/resume so compact hosts recover `FLOW_FORCE`, `HALT`, and hollow-done rules (`pin-v1.txt`).
  - AgentKit (`ak:*`) aliases mapped across references.
  - C5 runner integrity check: pack-time SHA-256 in `portable-manifest.json` and bundled `manifest-hashes.json` receipt, verified via `flow doctor`.
- Theme-aware brand header lockups across docs and wrappers.

### Fixed
- **Runner concurrency lock:** Atomic `set -C` lock claim guard in `flow.sh` and `attestations.sh` to prevent `mkdir` race condition (#22).
- **Cross-platform CI hardening:** Normalized harness `_db.py` path for Windows MSYS, fixed i18n CRLF test handling on Windows Git, and expanded Windows CI bash-suite timeout to 60m.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/`.
- Install: **`npx @manhquy/flow-skill@latest`**.

## [0.7.4] — 2026-10-11 — ships skill v0.33.0 (stable / latest)

Documentation and brand release. Adds theme-aware gate-mark brand header to npm-wrapper READMEs (English and Vietnamese). Ships skill product **v0.33.0**. Installer CLI contract unchanged. Publishes to dist-tag **`latest`**.

### Added
- Theme-aware brand header lockup (`brand-lockup-dark.svg` / `brand-lockup-light.svg`) to `npm-wrapper/README.md` and `npm-wrapper/README_VN.md`.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/`.
- Install: **`npx @manhquy/flow-skill@latest`**.

## [0.7.3] — 2026-09-17 — ships skill v0.33.0 (stable / latest)

Skill-content release. Ships skill product **v0.33.0** (`status --json` /
`resume --json`, Stage 05 heading map — see root `CHANGELOG.md`
`## 0.33.0`). Installer CLI contract unchanged. Publishes to dist-tag
**`latest`**.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/`.
- Install: **`npx @manhquy/flow-skill@latest`**.

## [0.7.2] — 2026-09-11 — ships skill v0.32.0 (stable / latest)

Skill-content release. Ships skill product **v0.32.0** (mid-tier dispatcher,
mechanical scanners, `law/CODING.md`, gate-examples, split `gate-rules.md` —
see root `CHANGELOG.md` `## 0.32.0`). Installer CLI contract unchanged.
Publishes to dist-tag **`latest`**.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/`.
- Install: **`npx @manhquy/flow-skill@latest`**.

## [0.7.1] — 2026-08-21 — ships skill v0.31.0 (stable / latest)

Skill-content release. Graduates **0.7.1-next.0** to stable. Ships skill product
**v0.31.0** (see root `CHANGELOG.md` `## 0.31.0`). Installer CLI contract
unchanged. Publishes to dist-tag **`latest`**.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/`.
- Install: **`npx @manhquy/flow-skill@latest`**.

## [0.7.1-next.0] — 2026-08-20 — ships skill v0.31.0 (eval receipts + host-agnostic parallel + value-first docs)

Skill-content release. Re-ships skill product **v0.31.0** (see root
`CHANGELOG.md` `## 0.31.0`). Installer CLI contract unchanged. Publishes to
dist-tag **`next`**.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/`.
- Install (prerelease): **`npx @manhquy/flow-skill@next`**.

## [0.7.0] — 2026-08-14 — ships skill v0.30.0 (discipline-layer identity + CI/eval hardening)

Skill-content release. Ships skill product **v0.30.0**: identity ADR (gates and
receipts, never the runtime), keyless `eval --record`/`--replay`, pack-rehearsal,
`all-checks-passed`, macOS live-eval refuse-guard, B1-S `fcdd`/`fcde` (see root
`CHANGELOG.md` `## 0.30.0`). Installer CLI contract unchanged. Publishes to
dist-tag **`latest`**.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/`.
- Install: **`npx @manhquy/flow-skill@latest`**.

## [0.6.0] — 2026-08-13 — ships skill v0.29.0 (spec-kit imports + converge)

Skill-content release. Ships skill product **v0.29.0**: `/flow clarify`, card
independent-test field, `/flow converge`, converge eval modality (see root
`CHANGELOG.md` `## 0.29.0`). Installer CLI contract unchanged. Publishes to
dist-tag **`latest`**.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/`.
- Install: **`npx @manhquy/flow-skill@latest`**.

## [0.5.0] — 2026-08-11 — ships skill v0.28.0 (attested execution)

Installer minor: bundles skill **v0.28.0** (risk + attestation receipts + auto trust plane).
Installer CLI contract unchanged. Prerelease dist-tag policy: **`next`**.

## [0.4.1] — 2026-08-11 — README + CLI help install UX

Docs-only installer release (same skill **v0.27.0**). Professional install section, full
standard-command recipes, `@latest`-only help EXAMPLES, dual-version accuracy.

## [0.4.0] — 2026-08-11 — ships skill v0.27.0 (harness authority continuity)

Skill-content release. Ships skill product **v0.27.0**: flow-owned durable authority,
SUPERSEDED GAP matrix, R-IMPROVE-HARNESS ritual, brownfield Evidence ledger + material-authority
stop (see root `CHANGELOG.md` `## 0.27.0`). Publishes to dist-tag **`latest`**.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/` (48 test suites green at ship).
- Install: **`npx @manhquy/flow-skill@latest`**.

## [0.3.1] — 2026-08-11 — help USAGE shows @latest

### Fixed
- CLI `--help` USAGE line: `@rc` → **`@latest`** (rc channel retired).

## [0.3.0] — 2026-08-11 — ships skill v0.26.0 (hollow-done trust floor)

Skill-content release; **installer code unchanged** vs 0.2.1. Ships skill product **v0.26.0**
(mechanical multi-signal done Evidence floor, ready/graph re-validate, fcdc residual fixture;
see root `CHANGELOG.md` `## 0.26.0`). Publishes to dist-tag **`latest`**.

### Changed
- Bundled skill tree re-synced from monorepo `skills/flow/` (48 test suites green at ship).
- Install command remains **`npx @manhquy/flow-skill@latest`**.

## [0.2.1] — 2026-08-01 — docs sync (`@latest` canonical, `rc` retired)

Docs-only installer release. **No CLI, detection, lock, or target change** vs 0.2.0 — same
tarball behavior; this exists so npmjs.com renders the corrected README.

### Changed
- Canonical install command is now **`npx @manhquy/flow-skill@latest`** everywhere. Bare
  `npx @manhquy/flow-skill` can re-run a stale npx cache; `@latest` forces the newest release.
- Dropped the `@rc` channel from user-facing docs. The `rc` dist-tag had drifted to
  `0.1.0-rc.3` (behind `latest`), so following `@rc` silently downgraded users. `rc` is
  retired on the registry (`npm dist-tag rm @manhquy/flow-skill rc`); use `@next` for any
  future pre-release.
- Clarified that `npm i` never installs the skill — the CLI must be **run**.

## [0.2.0] — 2026-07-27 — ships skill v0.25.0

Skill-content release; **installer code unchanged** vs 0.1.0. Ships skill product **v0.25.0**
(graph executor, opt-in and dark until `FLOW_GRAPH_EXECUTOR=1`; see root `CHANGELOG.md`
`## 0.25.0`). Publishes to dist-tag `latest`.

## [0.1.0] — 2026-07-19 — GA (first stable, `latest`)

First stable release of the installer. Graduates the rc.1→rc.3 line after two live OIDC
publishes + independent verification; publishes to dist-tag **`latest`** so bare
`npx @manhquy/flow-skill` / `npm i` resolves it (no manual dist-tag promotion needed).

### Changed
- Ships skill product **v0.24.0** (harness trust-align — honest `proof_source`, STRICT durable
  modes, canonical harness skill; see root `CHANGELOG.md` `## 0.24.0`). rc.1–rc.3 shipped v0.22.0.
- No installer code change vs rc.3 — same CLI, detection, lock, and five install targets
  (Claude, Codex, Antigravity, Cursor, universal `~/.agents/skills`).

## [0.1.0-rc.3] — 2026-07-18

Ships the same skill product **v0.22.0** as rc.2, plus pipeline/UX fixes found after the first
OIDC publish + independent verification.

### Fixed
- **Nightly registry health false-red:** `scripts/smoke.mjs` ran `npx` from inside
  `npm-wrapper/`, so npx resolved the **local workspace package** instead of the registry
  (`flow-skill: not found`) even when the published package was healthy. Smoke now uses an
  empty temp cwd + `npx --package=… flow-skill`; nightly runs from `$RUNNER_TEMP`.
- **CI bash-suite Windows cancelled at 15m:** full 33-suite run needs ~20–25m on Windows Git
  Bash (measured run `29630992330` — mid-`test_flow_eval` when cut). `timeout-minutes` is now
  **30 on windows-latest**, 15 elsewhere. `tests/run_all.sh` prints per-suite `wall_s`.
- **`promote_to`:** early-exit before install/test (no full job burn); input description states
  it is **manual-only** (OIDC cannot `npm dist-tag add` — E401 on run `29556075144`).

### Added
- Dual-version UX: `--help` shows `flow-skill v<pkg> (ships skill v<skill>)`; JSONL `plan`
  event gains additive `skillVersion`. Unit tests pin values from `package.json` + `SKILL.md`.

### Changed
- `bin/cli.mjs` git mode `100755` (executable bit in tarball).

## [0.1.0-rc.2] — 2026-07-17 — LIVE (published 2026-07-17, `latest` + `rc` both point here)

Ships `skills/flow` v0.22.0 (concierge front-door + standalone native rituals — see the root
repo's CHANGELOG.md `## 0.22.0` entry for the full skill-content changelog). This wrapper
release fixes the actual reported installer bug, adds a 5th install target (Cursor), and fixes
two hardening items found while verifying it all.

### Fixed — the reported symptom (A0)
- **Antigravity users installing via `npx` got no guidance and saw a silent `/flow`-not-found.**
  A freshly-installed skill isn't discovered by an agent until it reloads; the post-install
  summary line only ever told Claude + Codex users what to do. Every installed target now gets
  its own restart/reload hint (`bin/cli.mjs`'s `doneLine()`, `install.sh`, `install.ps1` — all
  three entry points, built from the actual installed-targets list, not a static string).

### Fixed — hardening found during verification
- `scripts/sync.mjs` baked an **absolute local filesystem path** (e.g. `D:\project\flow\...`)
  into `skills-manifest.json`'s `source` field, and that file ships inside the published
  tarball (`package.json` `files:`) — leaking local machine layout and being non-reproducible
  across dev machines/CI. Now emits a repo-relative `"../skills/flow"` (or a literal
  `"$FLOW_SKILL_SRC (override)"` marker when the env override is used).
- `pretest: node scripts/sync.mjs` — the bundled `skills/flow/` tree is gitignored
  (regenerated by `npm run sync`/`prepack`); a fresh checkout now gets it automatically before
  `npm test` instead of failing with a missing/stale bundle.
- `--test-concurrency=1` pinned on the `test` script — the two new real (non-dry-run) CLI
  install tests below, run in parallel with `lock-atomicity.test.mjs`'s own child-process
  spawns, intermittently starved on Windows (spurious non-zero exit unrelated to any of the
  three files' own logic, confirmed by serialized re-runs going 38/38 green repeatedly vs an
  occasional false-red in parallel). Total suite time impact: negligible (~1-2s).

### Added — 5th install target: Cursor
- New `cursor` target → `~/.cursor/skills/flow`. **Marker is `.cursor/skills`, never bare
  `.cursor`** — the bare dir holds unrelated editor config (settings, caches, `argv.json`) that
  exists for every Cursor user, and a bare marker would have silently auto-installed flow under
  `--yes` for anyone with Cursor installed at all (the exact false-positive class the existing
  Antigravity `~/.gemini` guard already dodges).
- **Path confirmed by a live probe on the dev machine, not documentation/web research**: found a
  real pre-existing symlink `~/.cursor/skills/find-skills -> ~/.agents/skills/find-skills`,
  empirically proving Cursor's actual skill-read location and that it already consumes content
  from the universal Agent-Skills home (see below).
- `agents` target relabeled "Agents home — universal Agent-Skills home" — it's the shared
  directory the open Agent Skills standard ([agentskills.io](https://agentskills.io), Anthropic,
  now stewarded by the Agentic AI Foundation) defines, which spec-compliant tools beyond this
  installer's named targets (Cursor confirmed; ~30 others per the standard's adoption) can read.
- **Honesty limit, not overclaim**: Cursor has no discoverable headless CLI (`cursor agent --help`
  falls through to generic IDE flags, no `-p`/`exec` print-mode). Unlike Antigravity (`agy -p`)
  and Codex (`codex exec`), the installed skill's *runner execution* inside Cursor is not
  independently live-verified here — install correctness is (real scratch-`$HOME` test, content
  lands at the confirmed path). README/CHANGELOG say "install verified, runner not yet
  independently confirmed" rather than claiming parity with the other two targets.
- `--all` now installs 5 targets; every "4 target(s)" mention across `--help`, both root READMEs,
  and both npm-wrapper READMEs updated to 5 (the count in `--help` is now derived from
  `TARGETS.length` so it cannot drift again).

### Added — tests
- `test/detect.test.mjs`: 2 new cases — bare `.cursor` does NOT trigger detection (the
  false-positive regression guard), `.cursor/skills` present → detected at the confirmed dest.
- `test/cli.test.mjs`: three REAL (non-dry-run, scratch-`$HOME`) installs asserting the Done-line
  restart hint — `antigravity` alone, `cursor` alone (this one caught a real bug: the Done-line
  printed empty for a cursor-only install because Cursor wasn't yet in `RESTART_HINTS` when it
  was written — fixed same-session), and `claude,codex` (proving the old Codex hint survives and
  no unrelated agent line leaks in).
- `test/sync-manifest.test.mjs`: asserts `skills-manifest.json.source` is never an absolute path.
- `tests/test_flow_antigravity_integration.sh` (root repo bash suite): 4 new assertions —
  both `install.sh` and `install.ps1` carry the Antigravity restart/reload hint, and the old
  hardcoded Claude+Codex-only Done line is gone from both.

### Fixed — CI publish guard (found on the actual first real run of this workflow)
- `publish-npm-wrapper.yml`'s `Guard — assert no NODE_AUTH_TOKEN present (OIDC only)` step
  **hard-failed every run, including this release's first attempt** (run `29554226397`,
  2026-07-17). Root-caused via a temporary diagnostic step (added, run 3×, removed same
  session): `NODE_AUTH_TOKEN` is unset right after `actions/checkout@v4` but becomes a real
  short-lived OIDC-exchanged value the instant `actions/setup-node@v4` runs with
  `registry-url` set — that's the current `actions/setup-node@v4` (a moving tag) doing its own
  native npm OIDC handling, not a leaked static secret. The guard's 2026-07-12 design assumed
  the older model where `npm publish` alone performed the OIDC exchange with nothing set
  beforehand; it never matched real `actions/setup-node@v4` behavior and had a 0% pass rate
  since the day it was written. **Removed** — see the workflow file's inline comment for the
  full evidence chain.
- **npm Trusted Publisher was never actually bound** on npmjs.com for this package (confirmed:
  first real publish attempt after the guard fix still 404'd — `PUT
  .../@manhquy%2fflow-skill — Not found`). The 2026-07-12 runbook flagged this config as `TBD`
  and it was never closed out. Configured now: `owner=manhquydev`, `repo=flow-skill`,
  `workflow=publish-npm-wrapper.yml`, `environment=npm-publish`. `npm publish --provenance`
  now succeeds via pure OIDC — confirmed live, SLSA attestation present.
- **`npm dist-tag add` does NOT work via OIDC** (confirmed live: `E401 Unable to authenticate`
  even immediately after a successful OIDC-authenticated publish in the same job). npm has not
  extended Trusted Publishing to this endpoint yet (matches
  `plans/reports/researcher-260712-1006-npm-trusted-publisher-first-publish-edge-cases-report.md`
  item #12, "OIDC support in development", no ship date). Promoting `0.1.0-rc.2` to `latest`
  required the same manual Granular-Access-Token-with-Bypass-2FA flow used for the rc.1
  bootstrap publish — see `RELEASE_CHECKLIST.md` for the exact steps and why this account
  (created 2026-07-11, after npm's Sept-2025 TOTP-enrollment cutoff) has no other CLI-auth path
  for write operations.

### Release command (already run for this release)
```
cd npm-wrapper && npm test   # confirmed green first
git tag npm@0.1.0-rc.2 && git push origin npm@0.1.0-rc.2   # triggered the workflow (after the guard fix + TP config above)
```

## [0.1.0-rc.1] — 2026-07-12

**LIVE on npm**: https://www.npmjs.com/package/@manhquy/flow-skill

Initial release candidate. Published manually to bootstrap npm Trusted Publisher (which requires the package to exist first). rc.2+ will be published from CI with OIDC + SLSA L2 provenance.

Publish details (for the record):
- Method: Granular Access Token with `Bypass 2FA` (created + used + revoked within 60s from the maintainer's local machine).
- No provenance on this bootstrap version (`npm publish --provenance` requires a supported CI environment; laptop publish is not).
- Dist-tags at publish: `{rc: 0.1.0-rc.1, latest: 0.1.0-rc.1}` — npm auto-populated `latest` on first publish. Docs advise pinning `@rc` or `@0.1.0-rc.1` explicitly.
- Tarball: 76 files, 203 KB gzipped, 566 KB unpacked.

Ships to the `rc` npm dist-tag.

### Post-implementation audit fixes (before first publish)
- **installer:** `acquireLock` was TOCTOU-racy — switched to atomic `writeFileSync(..., { flag: 'wx' })` so two `npx` runs cannot both acquire.
- **installer:** dropped `EACCES` from `withRetry` — POSIX permission errors are almost never transient; retrying only masked the honest error with ~1.3 s of latency.
- **installer:** dropped the post-copy `assertNoSymlinks(destDir)` walk — it would have rejected legitimate Windows NTFS junctions users may have placed under their skills tree. The source-side scan is the actual security control.
- **detect:** `~/foo` template resolution now uses `path.join(...)` so Windows dests no longer surface mixed separators in `--json` output.
- **cli:** removed the aspirational "hit Ctrl+C twice to hard-exit" branch — synchronous install loop cannot be preempted by signal handlers, and the second-strike `process.exit(130)` would have leaked the current install's advisory lock.
- **workflow:** `npm pack --dry-run --json` now runs with `--ignore-scripts` so `prepack` stdout does not corrupt the JSON audit payload.
- **workflow:** pre-release semver can never be published to dist-tag `latest` (belt-and-suspenders guard alongside the tag-name auto-derivation).
- **workflow:** `child_process` guard narrowed to import statements only — the old verb-based regex false-hit `RegExp.prototype.exec` and code comments containing "exec".
- **docs:** README EN + VN now recommend `@rc` (dist-tag) during the RC window and explain why `@0.1.x` will not resolve to a pre-release. Full JSONL event/field/exit-code contract table added. Troubleshooting section covers `EBUSY`/stale lock/version pin/Node floor.
- **docs:** dropped stale `import.meta.dirname` justification for the Node ≥20.11 floor — the real reasons are `node:util.parseArgs` (stable) and `node:test`.
- **docs:** SECURITY.md reframes `skills-manifest.json` as a completeness signal, not a tamper-detection primitive (that role belongs to npm provenance).
- **package.json:** dropped stale `opencode` keyword — no opencode target is shipped.

### Pre-publish critical fixes (caught during first live `npm publish` attempt)
- **`package.json.bin`**: value was `./bin/cli.mjs` — npm strips the leading `./` and warns "invalid and removed", meaning the published tarball would have shipped with NO `flow-skill` executable. `npx @manhquy/flow-skill` would have failed to find the command. Fixed to `bin/cli.mjs` per `npm pkg fix`.
- **Tarball weight**: `skills/flow/harness/__pycache__/` was shipping 9 Python bytecode files (~230 KB) — regenerated at runtime, different for each Python minor. `scripts/sync.mjs` now filters `__pycache__/`, `*.pyc`, `*.pyo`, and OS junk during copy. Both the copy and the completeness check share one predicate so the counts still line up. Tarball dropped 786 KB → 553 KB unpacked (298 KB → 198 KB gzipped).

### Publish-path corrections (research-driven, 2026-07 npm docs)
- **engines:** bumped from `>=20.11.0` → `>=22.14.0`. Node 20 reached end-of-life April 2026, and npm OIDC Trusted Publisher (the whole point of our publish workflow) requires npm >=11.5.1 which ships bundled with Node 22.14+. Older Node bundles npm 10.x which fails the OIDC handshake with a misleading 404. Runtime version guard in `bin/cli.mjs` matches.
- **workflow:** `.github/workflows/publish-npm-wrapper.yml` `node-version` bumped from `20.11` → `22`, plus an explicit `npm install -g npm@latest` step so the runner always has the OIDC-capable npm.
- **CI:** new `.github/workflows/ci.yml` — cross-OS matrix (`ubuntu-latest × macos-latest × windows-latest`) × Node `[22, 24]`. Runs on push/PR touching `npm-wrapper/**` or the skill content. Includes tarball-size gate and the `child_process` import guard.

### Additional test coverage
- `test/lock-atomicity.test.mjs` — 9 tests locking down the audit-fix regressions: `acquireLock` `wx` semantics, corrupted lock reclamation, `withRetry` no-longer-retries `EACCES`, `withRetry` still retries `EBUSY`/`EPERM`/`ENOTEMPTY`, `detect.mjs` OS-separator normalization for Claude and Antigravity dests.

### Developer tooling
- `scripts/smoke.mjs` — post-publish end-to-end verifier. Runs `npm view` for version + provenance, then `--help`, `--dry-run --json`, and a real install into a scratch `$HOME`. Invoke as `npm run smoke -- <version>`.
- `.github/ISSUE_TEMPLATE/bug-report-npm-wrapper.yml` + `.github/PULL_REQUEST_TEMPLATE.md` — structured intake.

### Added
- `npx @manhquy/flow-skill` installer for 4 coding-agent targets: Claude Code, Codex CLI, Agents home, Antigravity (CLI + IDE).
- Interactive multi-select prompt via `@clack/prompts` when stdin/stdout are TTY.
- Non-interactive flags: `--yes`, `--target`/`-t` (repeatable + comma form), `--all`, `--project`, `--dir`, `--json`, `--dry-run`, `--help`.
- JSONL streaming (`--json`) with `plan`, `install:start`, `install:done`, and `summary` events.
- Pure Node install path — no shell/PowerShell spawn, single code path across macOS/Linux/Windows.
- Semantic parity with upstream `install.sh:24-27`: clean 6 subdirs (`runner`, `_templates`, `law`, `references`, `harness`, `playbooks`) then merge-copy. User files outside those subdirs are preserved.
- Defense: symlink rejection at sync and install time. Advisory lock to reduce concurrent-run races. `EBUSY`/`EPERM`/`ENOTEMPTY`/`EACCES` retry with 100/300/900 ms backoff.
- `chmod +x` on `runner/flow.sh` (parity with `install.sh:27`; no-op on Windows NTFS).
- `--project` scope enforced to Claude only (agent-contract limitation).
- 35 tests via `node:test` across 4 suites — installer semantics, detection markers, CLI black-box smoke, TOCTOU + retry lock-atomicity regression suite.
- Runtime Node version guard (>=22.14.0) — floor set by npm OIDC Trusted Publisher requirements (npm >=11.5.1 ships with Node 22.14+) and by Node 20 reaching end-of-life April 2026; `engines` in `package.json` matches.

### Security
- Bundled `skills/flow` synced from upstream `flow-skill` repo via `scripts/sync.mjs`; `skills-manifest.json` records file count + list for post-hoc verification.
- No `postinstall` hook. `prepack` runs `sync.mjs` on the dev machine only and is not in the published tarball.
- GitHub Actions trusted publishing: OIDC-only, required-reviewer environment, `npm publish --provenance` (SLSA Level 2).
- README and docs pin `@0.1.x` semver rather than `@latest`.

### Notes
- v0.1.0-rc.N is a pre-release channel. Test explicitly with `npx @manhquy/flow-skill@0.1.0-rc.1`. Pinning `@0.1.x` does not fetch pre-release versions.
- Promotion criterion from rc → stable v0.1.0: 7 days with no critical bug reports, all success criteria (documented in the project's plan artifact) manually verified across macOS + Linux + Windows, and at least one external tester install.
