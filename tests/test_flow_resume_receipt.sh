#!/usr/bin/env bash
# Tests for receipt verification in flow resume (FEAT-RESUME-RECEIPT-VERIFY).
# Verifies:
#   1. Stage resume warns when semantic receipt is missing/stale/red, silent when current.
#   2. Card resume (not done) renders the 'receipts:' block for semantic and live.
#   3. Card resume (done) warns when receipt is not current, already-done when current.
# Run: bash tests/test_flow_resume_receipt.sh
# Exit 0 = all pass, 1 = any fail.

set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
RUN="$HERE/../skills/flow/runner/flow.sh"
unset FLOW_HARNESS_DISABLE
export FLOW_LOG_DISABLE=1
pass=0; fail=0
ck()  { if [ "$1" = "$2" ]; then echo "  ok   [$3]"; pass=$((pass+1)); else echo "  FAIL [$3] expected='$1' got='$2'"; fail=$((fail+1)); fi; }
has() { if printf '%s' "$1" | grep -q "$2"; then echo "  ok   [$3]"; pass=$((pass+1)); else echo "  FAIL [$3] (missing: $2)"; fail=$((fail+1)); fi; }
no()  { if printf '%s' "$1" | grep -q "$2"; then echo "  FAIL [$3] (unexpected: $2)"; fail=$((fail+1)); else echo "  ok   [$3]"; pass=$((pass+1)); fi; }

setup_repo() {
  SB="$(mktemp -d)"; export FLOW_PROJECT_ROOT="$SB"
  export HOME="$SB/home"
  mkdir -p "$SB/home" "$SB/flow" "$SB/cards" "$SB/bin"
  # Positive receipts are defined against a scratch Git installation. HOME alone
  # does not isolate inherited system filters (e.g. Git LFS on hosted runners).
  # The evidence test below also opts back into a synthetic system filter.
  local test_cfg="$SB/home/test.gitconfig"
  if command -v cygpath >/dev/null 2>&1; then test_cfg="$(cygpath -m "$test_cfg")"; fi
  export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$test_cfg"
  unset GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
  for s in 00-idea 01-research 02-scope 03-prd 04-adr 05-contract; do
    printf '# %s\n## Gate\n- [x] ok\n\nbody for %s\n' "$s" "$s" > "$SB/flow/$s.md"
  done
  printf '# C-001\nstatus: todo\ndeps: none\nimplements: none\nrisk: standard\nrisk-reason: standard feature\nrisk-ack: none\n## Scope\none\n## Allowed files\nbin/\n## Verify\n- [x] true\n## Done-evidence\ncli runs\n## Evidence\n$ curl https://x/healthz -> 200 PASS\n' > "$SB/cards/C-001.md"
  cat > "$SB/bin/semantic_owner.sh" <<'EOS'
#!/usr/bin/env bash
set -u
fp=""; while [ $# -gt 0 ]; do case "$1" in --subject-fingerprint) shift; fp="${1:-}";; esac; shift 2>/dev/null || true; done
printf 'schema: flow-semantic-result/v1\nsubject_fingerprint: %s\nverdict: pass\ncritical_count: 0\nhigh_count: 0\nevidence_ref: none\n' "$fp"
EOS
  chmod +x "$SB/bin/semantic_owner.sh"
  cat > "$SB/bin/live_probe.sh" <<'EOS'
#!/usr/bin/env bash
exit 0
EOS
  cat > "$SB/bin/live_oracle.sh" <<'EOS'
#!/usr/bin/env bash
set -u
rev=""; while [ $# -gt 0 ]; do case "$1" in --subject-revision) shift; rev="${1:-}";; esac; shift 2>/dev/null || true; done
printf '%s\n' "$rev"
EOS
  chmod +x "$SB/bin/live_probe.sh" "$SB/bin/live_oracle.sh"
  cat > "$SB/bin/owner_stage_05.txt" <<EOF
schema: flow-attestation-owner/v1
kind: semantic_gate
subject_id: 05-contract
target_id: none
command: repo:bin/semantic_owner.sh
revision_oracle: none
EOF
  cat > "$SB/bin/owner_card_semantic.txt" <<EOF
schema: flow-attestation-owner/v1
kind: semantic_gate
subject_id: C-001
target_id: none
command: repo:bin/semantic_owner.sh
revision_oracle: none
EOF
  cat > "$SB/bin/owner_card_live.txt" <<EOF
schema: flow-attestation-owner/v1
kind: live_verify
subject_id: C-001
target_id: local-cli
command: repo:bin/live_probe.sh
revision_oracle: repo:bin/live_oracle.sh
EOF
  git -C "$SB" init -q
  git -C "$SB" config user.email "t@example.com"
  git -C "$SB" config user.name "T"
  git -C "$SB" add -A && git -C "$SB" commit -qm init
}

echo "A) stage resume: warns when stage semantic receipt is missing"
setup_repo
out="$(bash "$RUN" resume 2>&1)"; rc=$?
ck 0 "$rc" "resume exits 0"
has "$out" "WARNING: stage 05-contract semantic receipt is missing" "missing stage receipt triggers warning"
rm -rf "$SB"

echo "B) stage resume: silent when stage semantic receipt is current"
setup_repo
bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_stage_05.txt >/dev/null
out="$(bash "$RUN" resume 2>&1)"; rc=$?
ck 0 "$rc" "resume exits 0"
no "$out" "WARNING: stage 05-contract semantic receipt" "current stage receipt emits no warning"
rm -rf "$SB"

echo "C) stage resume: warns when stage semantic receipt is stale"
setup_repo
bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_stage_05.txt >/dev/null
echo "extra line" >> "$SB/flow/05-contract.md"
git -C "$SB" add -A && git -C "$SB" commit -qm "edit stage"
out="$(bash "$RUN" resume 2>&1)"; rc=$?
ck 0 "$rc" "resume exits 0"
has "$out" "WARNING: stage 05-contract semantic receipt is stale" "stale stage receipt triggers warning"
rm -rf "$SB"

echo "D) stage resume: warns when stage semantic receipt is red"
setup_repo
bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_stage_05.txt >/dev/null
rp="$SB/.flow/attestations/semantic_gate/stage-05-contract.receipt"
awk '{sub(/verdict: pass/, "verdict: fail"); print}' "$rp" > "$rp.tmp" && mv "$rp.tmp" "$rp"
out="$(bash "$RUN" resume 2>&1)"; rc=$?
ck 0 "$rc" "resume exits 0"
has "$out" "WARNING: stage 05-contract semantic receipt is red" "red stage receipt triggers warning"
rm -rf "$SB"

echo "E) card resume (not done): displays 'receipts:' block with semantic and live status"
setup_repo
out="$(bash "$RUN" resume --card C-001 2>&1)"; rc=$?
ck 0 "$rc" "resume --card C-001 exits 0"
has "$out" "receipts:" "receipts block header rendered"
has "$out" "semantic: missing" "semantic receipt shown as missing"
has "$out" "live:     missing" "live receipt shown as missing"
rm -rf "$SB"

echo "F) card resume (not done): reflects minted semantic and live receipts"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm "app v1"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_card_semantic.txt >/dev/null
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_card_live.txt >/dev/null
out="$(bash "$RUN" resume --card C-001 2>&1)"; rc=$?
ck 0 "$rc" "resume --card C-001 exits 0"
has "$out" "receipts:" "receipts block header rendered"
has "$out" "semantic: current" "semantic receipt shown as current"
has "$out" "live:     current" "live receipt shown as current"
rm -rf "$SB"

echo "G) card resume (done): warns when receipt is missing instead of already-done"
setup_repo
sed -i 's/^status: todo/status: done/' "$SB/cards/C-001.md" 2>/dev/null || sed -i '' 's/^status: todo/status: done/' "$SB/cards/C-001.md"
out="$(bash "$RUN" resume --card C-001 2>&1)"; rc=$?
ck 0 "$rc" "resume --card C-001 exits 0"
has "$out" "WARNING: card C-001 receipt is missing" "done card with missing receipt warns"
no "$out" "card C-001 is already done" "does not report already done when receipt missing"
rm -rf "$SB"

echo "H) card resume (done): warns when receipt is stale"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm "app v1"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_card_semantic.txt >/dev/null
sed -i 's/^status: todo/status: done/' "$SB/cards/C-001.md" 2>/dev/null || sed -i '' 's/^status: todo/status: done/' "$SB/cards/C-001.md"
# Mutate repository after minting to make receipt stale
echo "edit" >> "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm "stale commit"
out="$(bash "$RUN" resume --card C-001 2>&1)"; rc=$?
ck 0 "$rc" "resume --card C-001 exits 0"
has "$out" "WARNING: card C-001 receipt is stale" "done card with stale receipt warns"
no "$out" "card C-001 is already done" "does not report already done when receipt stale"
rm -rf "$SB"

echo "I) card resume (done): warns when receipt is red"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm "app v1"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_card_semantic.txt >/dev/null
sed -i 's/^status: todo/status: done/' "$SB/cards/C-001.md" 2>/dev/null || sed -i '' 's/^status: todo/status: done/' "$SB/cards/C-001.md"
rp="$SB/.flow/attestations/semantic_gate/card-C-001.receipt"
awk '{sub(/verdict: pass/, "verdict: fail"); print}' "$rp" > "$rp.tmp" && mv "$rp.tmp" "$rp"
out="$(bash "$RUN" resume --card C-001 2>&1)"; rc=$?
ck 0 "$rc" "resume --card C-001 exits 0"
has "$out" "WARNING: card C-001 receipt is red" "done card with red receipt warns"
no "$out" "card C-001 is already done" "does not report already done when receipt red"
rm -rf "$SB"

echo "J) card resume (done): reports already-done when receipt is current"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm "app v1"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_card_semantic.txt >/dev/null
sed -i 's/^status: todo/status: done/' "$SB/cards/C-001.md" 2>/dev/null || sed -i '' 's/^status: todo/status: done/' "$SB/cards/C-001.md"
out="$(bash "$RUN" resume --card C-001 2>&1)"; rc=$?
ck 0 "$rc" "resume --card C-001 exits 0"
has "$out" "card C-001 is already done - see 'flow recall'" "reports already done when receipt current"
no "$out" "WARNING:" "no warning when receipt is current"
rm -rf "$SB"
echo "K) card resume (done): warns when live attempt is in progress / interrupted"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm "app v1"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_card_semantic.txt >/dev/null
sed -i 's/^status: todo/status: done/' "$SB/cards/C-001.md" 2>/dev/null || sed -i '' 's/^status: todo/status: done/' "$SB/cards/C-001.md"
mkdir -p "$SB/.flow/attestations/live_verify"
printf 'pid=9999\nstart=1000\nhost=test\n' > "$SB/.flow/attestations/live_verify/card-C-001.attempt"
out="$(bash "$RUN" resume --card C-001 2>&1)"; rc=$?
ck 0 "$rc" "resume --card C-001 exits 0 with attempt marker"
has "$out" "WARNING: card C-001 has a live attempt in progress or was interrupted" "attempt marker triggers warning"
no "$out" "card C-001 is already done" "does not report already done when attempt marker exists"
rm -rf "$SB"

echo "L) card resume (done): warns when live_verify receipt is stale or red"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm "app v1"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_card_semantic.txt >/dev/null
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_card_live.txt >/dev/null
sed -i 's/^status: todo/status: done/' "$SB/cards/C-001.md" 2>/dev/null || sed -i '' 's/^status: todo/status: done/' "$SB/cards/C-001.md"
rp="$SB/.flow/attestations/live_verify/card-C-001.receipt"
awk '{sub(/verdict: pass/, "verdict: fail"); print}' "$rp" > "$rp.tmp" && mv "$rp.tmp" "$rp"
out="$(bash "$RUN" resume --card C-001 2>&1)"; rc=$?
ck 0 "$rc" "resume --card C-001 exits 0 with red live receipt"
has "$out" "WARNING: card C-001 live receipt is red" "red live receipt triggers warning"
no "$out" "card C-001 is already done" "does not report already done when live receipt is red"
rm -rf "$SB"

echo "M) handoff evidence: use actual current receipts, no writes or command execution"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
# Put the metadata in the commit; the evidence view must still require both receipts.
awk '{sub(/^status: todo$/, "status: done"); print}' "$SB/cards/C-001.md" > "$SB/card.tmp" &&
  mv "$SB/card.tmp" "$SB/cards/C-001.md"
# Observe benign fixture calls, without altering their outputs.
for program in semantic_owner live_probe live_oracle; do
  f="$SB/bin/$program.sh"
  { head -1 "$f"; printf '%s\n' ': >> "${FLOW_PROJECT_ROOT:?}/.flow/fixture-ran"'; tail -n +2 "$f"; } > "$f.tmp"
  cat "$f.tmp" > "$f"; rm "$f.tmp"
done
printf "bin/owner_card_live.txt text eol=crlf\n" > "$SB/.gitattributes"
git -C "$SB" add -A && git -C "$SB" commit -qm "app and done metadata"
rev="$(git -C "$SB" rev-parse HEAD)"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_card_semantic.txt >/dev/null
ck 0 "$?" "fixture mints real semantic receipt"
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_card_live.txt >/dev/null
ck 0 "$?" "fixture mints real live receipt"
ck yes "$(test ! -f "$SB/.flow/fixture-ran" || printf yes)" "mint exercises a real fixture sentinel"
rm -f "$SB/.flow/fixture-ran"
py="$(command -v python3 2>/dev/null || command -v python 2>/dev/null)"
snaproot="$SB"
if command -v cygpath >/dev/null 2>&1; then snaproot="$(cygpath -m "$SB")"; fi
evidence_dump_state() {
  "$py" - "$snaproot" <<'PYSNAPSHOT'
import hashlib, json, sys
from pathlib import Path
root = Path(sys.argv[1])
items = [(p.relative_to(root).as_posix(), hashlib.sha256(p.read_bytes()).hexdigest() if p.is_file() else None)
         for p in root.rglob("*")]
print(json.dumps(sorted(items)))
PYSNAPSHOT
}
check_evidence() {
  local status="$1" semantic="$2" live="$3" result="$4" out ok
  local expected_rev="${5:-$rev}"
  # Enable normal logging for this command to prove the opt-in avoids all writes.
  out="$(unset FLOW_LOG_DISABLE; bash "$RUN" handoff-evidence C-001)" || out=""
  ok="$("$py" -c '
import json, sys
d = json.loads(sys.argv[1])
assert set(d) == {"kind", "schema_version", "card_id", "revision", "card_state", "semantic", "live", "result"}
assert (d["kind"], d["schema_version"], d["card_id"]) == ("card.handoff-evidence", 1, "C-001")
assert [d[k] for k in ("revision","card_state","semantic","live","result")] == [(None if sys.argv[2] == "null" else sys.argv[2]), *sys.argv[3:]], d
print("PASS")
' "$out" "$expected_rev" "$status" "$semantic" "$live" "$result")"
  ck PASS "$ok" "evidence distinguishes card=$status semantic=$semantic live=$live result=$result"
}
sr="$SB/.flow/attestations/semantic_gate/card-C-001.receipt"
lr="$SB/.flow/attestations/live_verify/card-C-001.receipt"
marker="$SB/.flow/attestations/live_verify/card-C-001.attempt"
before="$(evidence_dump_state)" || exit 1
check_evidence done pass pass verified
after="$(evidence_dump_state)" || exit 1
ck "$before" "$after" "evidence view leaves files, git index and usage sinks unchanged"
# A foreign shell Git override must not change which project supplies the commit.
GIT_DIR="$SB/not-a-repo" check_evidence done pass pass verified
ck "" "$(test ! -f "$SB/.flow/fixture-ran" || printf yes)" "receipt observation does not execute fixture commands"

git -C "$SB" config filter.fixture.clean cat
check_evidence done unknown unknown unverified
# Legacy GIT_CONFIG hides repo config from git-config while git-status ignores
# it and still executes repo clean filters. Verify both file and empty values
# still refuse without running an armed repo clean filter.
empty_cfg_path="$SB/.flow/empty.gitconfig"
: > "$empty_cfg_path"
empty_cfg="$empty_cfg_path"
if command -v cygpath >/dev/null 2>&1; then empty_cfg="$(cygpath -m "$empty_cfg")"; fi
GIT_CONFIG="$empty_cfg" check_evidence done unknown unknown unverified
GIT_CONFIG="" check_evidence done unknown unknown unverified
git -C "$SB" config filter.fixture.clean 'printf x > .flow/repo-filter-ran; cat'
printf 'src/app.py filter=fixture\n' >> "$SB/.gitattributes"
printf 'v2\n' > "$SB/src/app.py"
touch -t 202001010000 "$SB/src/app.py"
GIT_CONFIG="$empty_cfg" check_evidence done unknown unknown unverified
ck "" "$(test ! -f "$SB/.flow/repo-filter-ran" || printf yes)" "repo clean filter does not run with GIT_CONFIG file"
rm -f "$SB/.flow/repo-filter-ran"
GIT_CONFIG="" check_evidence done unknown unknown unverified
ck "" "$(test ! -f "$SB/.flow/repo-filter-ran" || printf yes)" "repo clean filter does not run with empty GIT_CONFIG"
rm -f "$empty_cfg_path" "$SB/.flow/repo-filter-ran"
git -C "$SB" config --unset filter.fixture.clean
git -C "$SB" restore --worktree -- .gitattributes src/app.py

# A system driver is visible even with a clean repo and private HOME.
# The test does not set any filter attribute or run the configured filter.
system_cfg="$SB/.flow/test-system.gitconfig"
git config --file "$system_cfg" filter.fixture.clean cat
if command -v cygpath >/dev/null 2>&1; then system_cfg="$(cygpath -m "$system_cfg")"; fi
GIT_CONFIG_NOSYSTEM=0 GIT_CONFIG_SYSTEM="$system_cfg" check_evidence done unknown unknown unverified
rm -f "$system_cfg"
check_evidence done pass pass verified

# Indexed submodules (160000) may carry their own filter drivers.
# Verify both repo-root and monorepo-subdirectory views refuse before inspecting
# the submodule, without running its configured clean filter.
make_filter_submodule() { # $1 dir -> prints submodule HEAD sha
  local sm="$1"
  mkdir -p "$sm"
  git -C "$sm" init -q
  git -C "$sm" config user.email "t@example.com"
  git -C "$sm" config user.name "T"
  printf '*.txt filter=fixture\n' > "$sm/.gitattributes"
  printf 'hello\n' > "$sm/file.txt"
  git -C "$sm" add -A && git -C "$sm" commit -qm "submod init"
  git -C "$sm" rev-parse HEAD | tr -d '\r'
}
arm_filter_submodule() { # $1 dir - configure clean filter and dirty a tracked file
  local sm="$1"
  git -C "$sm" config filter.fixture.clean 'printf x > .submod-filter-ran; cat'
  # Same byte length with a distinct mtime forces Git to run the clean filter if inspected.
  printf 'world\n' > "$sm/file.txt"
  touch -t 202001010000 "$sm/file.txt"
}

sub_sha="$(make_filter_submodule "$SB/submod")"
git -C "$SB" update-index --add --cacheinfo "160000,$sub_sha,submod"
ck 0 "$?" "index root-level submodule"
arm_filter_submodule "$SB/submod"
check_evidence done unknown unknown unverified
ck "" "$(test ! -f "$SB/submod/.submod-filter-ran" || printf yes)" "root-level submodule clean filter does not run"
GIT_LITERAL_PATHSPECS=1 check_evidence done unknown unknown unverified
ck "" "$(test ! -f "$SB/submod/.submod-filter-ran" || printf yes)" "root-level submodule clean filter does not run with GIT_LITERAL_PATHSPECS=1"
git -C "$SB" rm --cached -f -q submod
rm -rf "$SB/submod"
check_evidence done pass pass verified

mono="$(mktemp -d)"
mkdir -p "$mono/repo/subproject/cards" \
  "$mono/repo/subproject/.flow/attestations/semantic_gate" \
  "$mono/repo/subproject/.flow/attestations/live_verify"
cp "$SB/cards/C-001.md" "$mono/repo/subproject/cards/C-001.md"
cp "$sr" "$mono/repo/subproject/.flow/attestations/semantic_gate/card-C-001.receipt"
cp "$lr" "$mono/repo/subproject/.flow/attestations/live_verify/card-C-001.receipt"
git -C "$mono/repo" init -q
git -C "$mono/repo" config user.email "t@example.com"
git -C "$mono/repo" config user.name "T"
mono_sub_sha="$(make_filter_submodule "$mono/repo/submod")"
git -C "$mono/repo" add subproject/cards/C-001.md
git -C "$mono/repo" update-index --add --cacheinfo "160000,$mono_sub_sha,submod"
ck 0 "$?" "index sibling submodule in monorepo"
git -C "$mono/repo" commit -qm "monorepo with sibling submodule"
mono_rev="$(git -C "$mono/repo" rev-parse HEAD | tr -d '\r')"
arm_filter_submodule "$mono/repo/submod"
export FLOW_PROJECT_ROOT="$mono/repo/subproject"
check_evidence done unknown unknown unverified "$mono_rev"
ck "" "$(test ! -f "$mono/repo/submod/.submod-filter-ran" || printf yes)" "sibling submodule clean filter does not run from monorepo subdirectory"
GIT_LITERAL_PATHSPECS=1 check_evidence done unknown unknown unverified "$mono_rev"
export FLOW_PROJECT_ROOT="$SB"
ck "" "$(test ! -f "$mono/repo/submod/.submod-filter-ran" || printf yes)" "sibling submodule clean filter does not run from monorepo subdirectory with GIT_LITERAL_PATHSPECS=1"
rm -rf "$mono"

awk '{sub(/\r$/, ""); printf "%s\r\n", $0}' "$SB/bin/owner_card_live.txt" > "$SB/.flow/fixture-crlf"
cat "$SB/.flow/fixture-crlf" > "$SB/bin/owner_card_live.txt"
# Model an already checked-out CRLF file, not an unrefreshed stat-cache edit.
git -C "$SB" add -- bin/owner_card_live.txt
ck "" "$(git -C "$SB" diff --cached --name-only)" "CRLF normalizes to unchanged tracked bytes"
check_evidence done pass pass verified
git -C "$SB" restore --worktree -- bin/owner_card_live.txt

# Deterministic benign edits after the last receipt-time status returns.
real_git="$(command -v git)"
gitshim="$(mktemp -d)"
cat > "$gitshim/git" <<'EOS'
#!/usr/bin/env bash
case " $* " in
  *' status --porcelain=v1 '*)
    n=0
    if [ -f "$FLOW_PROJECT_ROOT/.flow/test-status-count" ]; then read -r n < "$FLOW_PROJECT_ROOT/.flow/test-status-count"; fi
    n=$((n+1)); printf '%s\n' "$n" > "$FLOW_PROJECT_ROOT/.flow/test-status-count"
    "$REAL_GIT" "$@"; rc=$?
    if [ "$n" -eq 3 ]; then
      case "${EVIDENCE_FIXTURE_CHANGE:-tracked}" in
        tracked) printf 'changed\n' >> "$FLOW_PROJECT_ROOT/src/app.py" ;;
        receipt) printf '\n' >> "$FLOW_PROJECT_ROOT/.flow/attestations/live_verify/card-C-001.receipt" ;;
      esac
    fi
    exit "$rc" ;;
esac
exec "$REAL_GIT" "$@"
EOS
chmod +x "$gitshim/git"
PATH="$gitshim:$PATH" REAL_GIT="$real_git" check_evidence unknown unknown unknown changed null
ck 4 "$(cat "$SB/.flow/test-status-count")" "observations bracket both receipt checks"
git -C "$SB" restore -- src/app.py

# Receipt bytes change while the tracked worktree and HEAD stay the same.
cp "$lr" "$gitshim/live.receipt"
rm -f "$SB/.flow/test-status-count"
receipt_head="$(git -C "$SB" rev-parse HEAD)"
receipt_status="$(git -C "$SB" status --porcelain=v1)"
PATH="$gitshim:$PATH" REAL_GIT="$real_git" EVIDENCE_FIXTURE_CHANGE=receipt \
  check_evidence unknown unknown unknown changed null
ck 4 "$(cat "$SB/.flow/test-status-count")" "receipt change happens between observations"
ck "$receipt_head" "$(git -C "$SB" rev-parse HEAD)" "receipt fixture leaves commit unchanged"
ck "$receipt_status" "$(git -C "$SB" status --porcelain=v1)" "receipt fixture leaves git status unchanged"
cat "$gitshim/live.receipt" > "$lr"
check_evidence done pass pass verified
rm -rf "$gitshim"

bash "$RUN" handoff-evidence C-1 >/dev/null 2>&1
ck 2 "$?" "reject short noncanonical ID with usage exit"
cp "$SB/cards/C-001.md" "$SB/cards/C-1000.md"
bash "$RUN" handoff-evidence C-1000 >/dev/null 2>&1
ck 2 "$?" "reject ID outside the v1 receipt contract even when the card exists"
rm "$SB/cards/C-1000.md"

awk '{sub(/^status: done$/, "status: todo"); print}' "$SB/cards/C-001.md" > "$SB/card.tmp"
mv "$SB/card.tmp" "$SB/cards/C-001.md"
check_evidence not_done pass pass unverified
git -C "$SB" restore -- cards/C-001.md


# Receipt backups stay in ignored run state, not the card contract.
cp "$sr" "$sr.save"; cp "$lr" "$lr.save"
: > "$marker"
check_evidence done pass interrupted unverified
rm "$marker"
rm "$lr"
check_evidence done pass missing unverified
cp "$lr.save" "$lr"
awk '{sub(/^verdict: pass$/, "verdict: fail"); print}' "$lr.save" > "$lr"
check_evidence done pass red unverified
awk '{sub(/^subject_id: C-001$/, "subject_id: C-002"); print}' "$sr.save" > "$sr"
cp "$lr.save" "$lr"
check_evidence done invalid pass unverified
awk '{sub(/^verdict: pass$/, "verdict: override"); print}' "$sr.save" > "$sr"
check_evidence done override pass override
cp "$sr.save" "$sr"
printf '# touched\n' >> "$SB/src/app.py"
git -C "$SB" add src/app.py && git -C "$SB" commit -qm "new revision"
rev="$(git -C "$SB" rev-parse HEAD)"
check_evidence done stale stale unverified
rm -rf "$SB"


echo
echo "RESULT: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
