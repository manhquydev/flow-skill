#!/usr/bin/env bash
# Phase 4: receipt substrate — parser, mint, stale, live.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
RUN="$HERE/../skills/flow/runner/flow.sh"
unset FLOW_HARNESS_DISABLE
export FLOW_LOG_DISABLE=1
pass=0; fail=0
ck()  { if [ "$1" = "$2" ]; then echo "  ok   [$3]"; pass=$((pass+1)); else echo "  FAIL [$3] expected=$1 got=$2"; fail=$((fail+1)); fi; }
has() { if printf '%s' "$1" | grep -qE "$2"; then echo "  ok   [$3]"; pass=$((pass+1)); else echo "  FAIL [$3]"; fail=$((fail+1)); fi; }

setup_repo() {
  SB="$(mktemp -d)"; export FLOW_PROJECT_ROOT="$SB"
  mkdir -p "$SB/flow" "$SB/cards" "$SB/bin"
  for s in 00-idea 01-research 02-scope 03-prd 04-adr 05-contract; do
    printf '# %s\n## Gate\n- [x] ok\n\ncontract body for %s\n' "$s" "$s" > "$SB/flow/$s.md"
  done
  printf '# C-001\nstatus: todo\ndeps: none\nimplements: none\nrisk: standard\nrisk-reason: ordinary feature work\nrisk-ack: none\n## Scope\none\n## Allowed files\nbin/\n## Verify\n- [ ] true\n## Done-evidence\ncli runs\n## Evidence\n(empty until done)\n' > "$SB/cards/C-001.md"
  # semantic producer
  cat > "$SB/bin/semantic_owner.sh" <<'EOS'
#!/usr/bin/env bash
set -u
fp=""; while [ $# -gt 0 ]; do case "$1" in --subject-fingerprint) shift; fp="${1:-}";; esac; shift 2>/dev/null || true; done
printf 'schema: flow-semantic-result/v1\nsubject_fingerprint: %s\nverdict: pass\ncritical_count: 0\nhigh_count: 0\nevidence_ref: none\n' "$fp"
EOS
  chmod +x "$SB/bin/semantic_owner.sh"
  # live probe + oracle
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
  cat > "$SB/bin/owner_semantic_stage.txt" <<EOF
schema: flow-attestation-owner/v1
kind: semantic_gate
subject_id: 05-contract
target_id: none
command: repo:bin/semantic_owner.sh
revision_oracle: none
EOF
  cat > "$SB/bin/owner_semantic_card.txt" <<EOF
schema: flow-attestation-owner/v1
kind: semantic_gate
subject_id: C-001
target_id: none
command: repo:bin/semantic_owner.sh
revision_oracle: none
EOF
  cat > "$SB/bin/owner_live.txt" <<EOF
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

echo "A) semantic stage mint + status current"
setup_repo
out="$(bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt 2>&1)"; ck 0 $? "stage mint"
has "$out" 'verdict=pass' "stage pass"
out="$(bash "$RUN" attest status 05-contract 2>&1)"
has "$out" 'current|semantic_gate' "status shows"
rm -rf "$SB"

echo "B) duplicate key receipt invalid"
setup_repo
bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null
rp="$SB/.flow/attestations/semantic_gate/stage-05-contract.receipt"
# inject duplicate verdict
printf '%s\nverdict: pass\n' "$(cat "$rp")" > "$rp"
out="$(bash "$RUN" attest status 05-contract 2>&1)"
has "$out" 'invalid|missing|stale|red' "dup treated non-current"
rm -rf "$SB"

echo "C) stage edit makes receipt stale"
setup_repo
bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null
echo "mutated" >> "$SB/flow/05-contract.md"
git -C "$SB" add -A && git -C "$SB" commit -qm mutate
out="$(bash "$RUN" attest status 05-contract 2>&1)"
has "$out" 'stale|invalid|missing|red' "stale after edit"
rm -rf "$SB"

echo "D) card semantic + live mint"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
# non-empty base..rev: commit a real code change after base
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm code1
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_semantic_card.txt >/dev/null; ck 0 $? "card semantic"
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null; ck 0 $? "live mint"
rm -rf "$SB"

echo "E) live non-zero fails"
setup_repo
printf '#!/usr/bin/env bash\nexit 3\n' > "$SB/bin/live_probe.sh"
chmod +x "$SB/bin/live_probe.sh"
git -C "$SB" add -A && git -C "$SB" commit -qm failprobe
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null 2>&1; ck 1 $? "live non-zero"
rm -rf "$SB"

echo "F) invalid usage exit 2 leaves no crash"
setup_repo
bash "$RUN" attest semantic >/dev/null 2>&1; ck 2 $? "usage 2"
rm -rf "$SB"

echo "G) reviewed non-card path change makes card semantic stale"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"
printf 'print("v1")\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm addapp
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_semantic_card.txt >/dev/null; ck 0 $? "mint with non-empty range"
printf 'print("v2")\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm changeapp
out="$(bash "$RUN" attest status C-001 2>&1)"
has "$out" 'stale|invalid|missing|red' "path edit stale"
rm -rf "$SB"

echo "G2) reject empty base==rev card semantic"
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_semantic_card.txt >/dev/null 2>&1
ck 2 $? "empty range exit 2"
rm -rf "$SB"

echo "H) Verify section change makes live receipt stale"
setup_repo
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null
# mutate Verify
sed -i 's/- \[ \] true/- [ ] true and more/' "$SB/cards/C-001.md" 2>/dev/null \
  || sed -i '' 's/- \[ \] true/- [ ] true and more/' "$SB/cards/C-001.md"
git -C "$SB" add -A && git -C "$SB" commit -qm verifyedit
out="$(bash "$RUN" attest status C-001 2>&1)"
has "$out" 'live_verify.*stale|live_verify card C-001: stale' "live verify edit stale"
# softer: any non-current for live
if printf '%s' "$out" | grep -qE 'live_verify card C-001: (stale|invalid|missing|red)'; then
  echo "  ok   [live non-current after Verify edit]"; pass=$((pass+1))
else
  echo "  FAIL [live still current after Verify edit: $out]"; fail=$((fail+1))
fi
rm -rf "$SB"

ck_status_output() {
  # $1 label  $2 expected_line_count  $3 actual_rc  $4 stdout  $5..$N required exact lines
  local label="$1" want_lines="$2" rc="$3" out="$4" norm stray nlines line
  shift 4
  ck 0 "$rc" "$label exit 0"
  norm="$(printf '%s\n' "$out" | tr -d '\r')"
  stray="$(printf '%s\n' "$norm" | grep -cxF 'missing' || true)"
  stray="$(printf '%s' "$stray" | tr -d ' \r')"
  ck 0 "$stray" "$label no stray missing line"
  nlines="$(printf '%s\n' "$norm" | wc -l | tr -d ' \r')"
  ck "$want_lines" "$nlines" "$label exact line count"
  for line in "$@"; do
    if printf '%s\n' "$norm" | grep -qxF "$line"; then
      echo "  ok   [$label line: $line]"; pass=$((pass+1))
    else
      echo "  FAIL [$label missing exact line: $line]"; fail=$((fail+1))
    fi
  done
}

echo "I) attest status stage output across missing, current, stale, invalid"
setup_repo
out="$(bash "$RUN" attest status 05-contract 2>/dev/null)"; rc=$?
ck_status_output "stage missing" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate stage 05-contract: missing" \
  "cost stage 05-contract: missing"

bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null
out="$(bash "$RUN" attest status 05-contract 2>/dev/null)"; rc=$?
ck_status_output "stage current" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate stage 05-contract: current" \
  "cost stage 05-contract: missing"

echo "mutated" >> "$SB/flow/05-contract.md"
git -C "$SB" add -A && git -C "$SB" commit -qm mutate_stage
out="$(bash "$RUN" attest status 05-contract 2>/dev/null)"; rc=$?
ck_status_output "stage stale" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate stage 05-contract: stale" \
  "cost stage 05-contract: missing"

printf 'not a valid receipt\n' > "$SB/.flow/attestations/semantic_gate/stage-05-contract.receipt"
out="$(bash "$RUN" attest status 05-contract 2>/dev/null)"; rc=$?
ck_status_output "stage invalid" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate stage 05-contract: invalid" \
  "cost stage 05-contract: missing"
rm -rf "$SB"

echo "J) attest status card output across missing, current, blocked-attempt, stale, red, invalid"
setup_repo
out="$(bash "$RUN" attest status C-001 2>/dev/null)"; rc=$?
ck_status_output "card missing" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate card C-001: missing" \
  "live_verify card C-001: missing"

base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm code_v1
bash "$RUN" attest semantic --card C-001 --base "$base" --revision HEAD --owner bin/owner_semantic_card.txt >/dev/null
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null
out="$(bash "$RUN" attest status C-001 2>/dev/null)"; rc=$?
ck_status_output "card current" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate card C-001: current" \
  "live_verify card C-001: current"

: > "$SB/.flow/attestations/live_verify/card-C-001.attempt"
out="$(bash "$RUN" attest status C-001 2>/dev/null)"; rc=$?
ck_status_output "card blocked-attempt" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate card C-001: current" \
  "live_verify card C-001: blocked-attempt"
rm -f "$SB/.flow/attestations/live_verify/card-C-001.attempt"

printf 'v2\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm code_v2
out="$(bash "$RUN" attest status C-001 2>/dev/null)"; rc=$?
ck_status_output "card stale" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate card C-001: stale" \
  "live_verify card C-001: stale"

printf '#!/usr/bin/env bash\nexit 3\n' > "$SB/bin/live_probe.sh"
chmod +x "$SB/bin/live_probe.sh"
git -C "$SB" add -A && git -C "$SB" commit -qm red_probe
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null 2>&1 || true
out="$(bash "$RUN" attest status C-001 2>/dev/null)"; rc=$?
ck_status_output "card red" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate card C-001: stale" \
  "live_verify card C-001: red"

printf 'not a valid receipt\n' > "$SB/.flow/attestations/semantic_gate/card-C-001.receipt"
printf 'not a valid receipt\n' > "$SB/.flow/attestations/live_verify/card-C-001.receipt"
out="$(bash "$RUN" attest status C-001 2>/dev/null)"; rc=$?
ck_status_output "card invalid" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate card C-001: invalid" \
  "live_verify card C-001: invalid"
rm -rf "$SB"

echo "K) path survival contrast: valid empty/card-only diff stays current vs unreadable base fails closed"
# K1: genuinely empty tree diff (distinct commits via --allow-empty) survives unrelated HEAD advance
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
git -C "$SB" commit --allow-empty -qm "empty_card_rev"
rev_empty="$(git -C "$SB" rev-parse HEAD)"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision "$rev_empty" --owner bin/owner_semantic_card.txt >/dev/null; ck 0 $? "mint on valid empty tree diff"
printf 'unrelated note\n' > "$SB/README.md"
git -C "$SB" add README.md && git -C "$SB" commit -qm "unrelated_head_advance"
out="$(bash "$RUN" attest status C-001 2>/dev/null)"; rc=$?
ck_status_output "valid empty diff survives advance" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate card C-001: current" \
  "live_verify card C-001: missing"
bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null; ck 0 $? "stage mint for empty-diff auto check"
bash "$RUN" auto >/dev/null; ck 0 $? "auto activates for empty-diff check"
bash "$RUN" check C-001 >/dev/null 2>&1; ck 0 $? "auto check passes when empty-diff receipt survives"

# K2: missing/unreachable 40-hex subject_base fails closed to stale when diff-tree fails
rp="$SB/.flow/attestations/semantic_gate/card-C-001.receipt"
awk '{sub(/^subject_base: .*/, "subject_base: deadbeefdeadbeefdeadbeefdeadbeefdeadbeef"); print}' "$rp" > "$rp.tmp" && mv "$rp.tmp" "$rp"
out="$(bash "$RUN" attest status C-001 2>/dev/null)"; rc=$?
has "$out" '^semantic_gate card C-001: stale$' "missing 40-hex base reports stale"
out_chk="$(bash "$RUN" check C-001 2>&1)"; ck 1 $? "auto check fails closed on missing 40-hex base"
has "$out_chk" 'BLOCK: card C-001 needs current semantic_gate receipt' "auto check blocks stale missing-base receipt"
rm -rf "$SB"

# K3: card-only diff (non-contract Evidence edit in base..rev) survives unrelated HEAD advance
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
awk '{sub(/^\(empty until done\)$/, "$ echo ok -> 0 PASS"); print}' "$SB/cards/C-001.md" > "$SB/cards/C-001.md.tmp" \
  && mv "$SB/cards/C-001.md.tmp" "$SB/cards/C-001.md"
git -C "$SB" add cards/C-001.md && git -C "$SB" commit -qm "card_evidence_only"
rev_card="$(git -C "$SB" rev-parse HEAD)"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision "$rev_card" --owner bin/owner_semantic_card.txt >/dev/null; ck 0 $? "mint on card-only diff"
printf 'unrelated note\n' > "$SB/README.md"
git -C "$SB" add README.md && git -C "$SB" commit -qm "unrelated_after_card_only"
out="$(bash "$RUN" attest status C-001 2>/dev/null)"; rc=$?
ck_status_output "card-only diff survives advance" 3 "$rc" "$out" \
  "auto: INACTIVE" \
  "semantic_gate card C-001: current" \
  "live_verify card C-001: missing"
rm -rf "$SB"

# K4: shallow clone (--depth=2) truncating subject_base while subject_revision and HEAD exist fails closed
setup_repo
base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm "c1_reviewed_rev"
rev_code="$(git -C "$SB" rev-parse HEAD)"
bash "$RUN" attest semantic --card C-001 --base "$base" --revision "$rev_code" --owner bin/owner_semantic_card.txt >/dev/null; ck 0 $? "mint before shallow clone"
printf 'unrelated\n' > "$SB/README.md"
git -C "$SB" add README.md && git -C "$SB" commit -qm "c2_unrelated_head"
bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null; ck 0 $? "stage mint before shallow clone"
bash "$RUN" auto >/dev/null; ck 0 $? "auto active before shallow clone"
# Full repo control: base is readable so receipt survives unrelated commit
out_full="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_full" '^semantic_gate card C-001: current$' "full repo control keeps receipt current"
bash "$RUN" check C-001 >/dev/null 2>&1; ck 0 $? "full repo control auto check passes"

SHALLOW="${SB}-shallow"
rm -rf "$SHALLOW"
git clone --no-local --depth=2 -q "$SB" "$SHALLOW"
ck 0 $? "shallow clone depth=2 succeeds"
br="$(git -C "$SB" rev-parse --abbrev-ref HEAD | tr -d '\r')"
git -C "$SHALLOW" checkout -q -B "$br"
cp -R "$SB/.flow" "$SHALLOW/.flow"
git -C "$SHALLOW" cat-file -e "${rev_code}^{commit}" 2>/dev/null; ck 0 $? "shallow repo retains subject_revision"
if git -C "$SHALLOW" cat-file -e "${base}^{commit}" 2>/dev/null; then
  ck 1 0 "shallow repo truncated subject_base"
else
  ck 0 0 "shallow repo truncated subject_base"
fi
export FLOW_PROJECT_ROOT="$SHALLOW"
out_sh="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_sh" '^semantic_gate card C-001: stale$' "shallow repo missing subject_base fails closed to stale"
out_sh_chk="$(bash "$RUN" check C-001 2>&1)"; ck 1 $? "shallow repo auto check fails closed"
has "$out_sh_chk" 'BLOCK: card C-001 needs current semantic_gate receipt' "shallow repo auto check blocks stale receipt"
rm -rf "$SHALLOW"

# K5: reviewed path deleted after subject_revision becomes stale
export FLOW_PROJECT_ROOT="$SB"
git -C "$SB" rm -q src/app.py && git -C "$SB" commit -qm "c3_delete_reviewed_path"
out_del="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_del" '^semantic_gate card C-001: stale$' "deleted reviewed path becomes stale"
rm -rf "$SB"

ck_next_receipt_warn() {
  # $1 label  $2 want_rc  $3 want_status ("none"|missing|stale|invalid|red)  $4 want_decision  $5 actual_rc  $6 stdout
  local label="$1" want_rc="$2" want_status="$3" want_decision="$4" rc="$5" out="$6" norm stray warn_cnt want_warn
  ck "$want_rc" "$rc" "$label exit $want_rc"
  norm="$(printf '%s\n' "$out" | tr -d '\r')"
  stray="$(printf '%s\n' "$norm" | grep -cE '^missing($|[[:space:]])' || true)"
  stray="$(printf '%s' "$stray" | tr -d ' \r')"
  ck 0 "$stray" "$label no stray missing line"
  warn_cnt="$(printf '%s\n' "$norm" | grep -c '^WARNING: stage 05-contract semantic receipt' || true)"
  warn_cnt="$(printf '%s' "$warn_cnt" | tr -d ' \r')"
  if [ "$want_status" = "none" ]; then
    ck 0 "$warn_cnt" "$label emits no stage semantic receipt warning"
  else
    ck 1 "$warn_cnt" "$label emits single stage semantic receipt warning line"
    want_warn="WARNING: stage 05-contract semantic receipt is $want_status (auto will require a current pass; see references/attestations.md)"
    if printf '%s\n' "$norm" | grep -qxF "$want_warn"; then
      echo "  ok   [$label exact warning: $want_status]"; pass=$((pass+1))
    else
      echo "  FAIL [$label missing exact warning: $want_warn]"; fail=$((fail+1))
    fi
  fi
  if printf '%s\n' "$norm" | grep -qxF "$want_decision"; then
    echo "  ok   [$label decision preserved]"; pass=$((pass+1))
  else
    echo "  FAIL [$label missing exact decision: $want_decision]"; fail=$((fail+1))
  fi
}

echo "L) flow next stage semantic receipt warning across missing, current, stale, red, invalid, and gate-blocked"
setup_repo
next_pass="PASS: stage 05-contract gate clean. Planning is COMPLETE."
next_fail="FAIL: gate for stage 05-contract is not clean; an earlier stage is still BLOCKED if later files exist."

out="$(bash "$RUN" next 2>/dev/null)"; rc=$?
ck_next_receipt_warn "next missing" 0 "missing" "$next_pass" "$rc" "$out"

bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null
out="$(bash "$RUN" next 2>/dev/null)"; rc=$?
ck_next_receipt_warn "next current" 0 "none" "$next_pass" "$rc" "$out"

echo "mutated" >> "$SB/flow/05-contract.md"
git -C "$SB" add -A && git -C "$SB" commit -qm mutate_stage_next
out="$(bash "$RUN" next 2>/dev/null)"; rc=$?
ck_next_receipt_warn "next stale" 0 "stale" "$next_pass" "$rc" "$out"

bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null
rp="$SB/.flow/attestations/semantic_gate/stage-05-contract.receipt"
awk '{sub(/verdict: pass/, "verdict: fail"); print}' "$rp" > "$rp.tmp" && mv "$rp.tmp" "$rp"
out="$(bash "$RUN" next 2>/dev/null)"; rc=$?
ck_next_receipt_warn "next red" 0 "red" "$next_pass" "$rc" "$out"

printf 'not a valid receipt\n' > "$rp"
out="$(bash "$RUN" next 2>/dev/null)"; rc=$?
ck_next_receipt_warn "next invalid" 0 "invalid" "$next_pass" "$rc" "$out"

bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null
printf '# 05-contract\n## Gate\n- [ ] pending\n\ncontract body for 05-contract\n' > "$SB/flow/05-contract.md"
git -C "$SB" add -A && git -C "$SB" commit -qm block_stage_next
out="$(bash "$RUN" next 2>/dev/null)"; rc=$?
ck_next_receipt_warn "next gate-blocked stale" 1 "stale" "$next_fail" "$rc" "$out"
rm -rf "$SB"

ck_same_bytes() { # $1 snap $2 live $3 label
  if cmp -s "$1" "$2"; then
    echo "  ok   [$3]"; pass=$((pass+1))
  else
    echo "  FAIL [$3] file bytes changed"; fail=$((fail+1))
  fi
}

echo "M) fail-closed Git error handling, non-overwrite invariant, and positive controls"
# M1: invalid revision/base & leading-dash option injection preserve existing valid receipts and chain.log
setup_repo
base_m1="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'm1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm m1_code
bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null; ck 0 $? "M1 valid stage semantic mint"
bash "$RUN" attest semantic --card C-001 --base "$base_m1" --revision HEAD --owner bin/owner_semantic_card.txt >/dev/null; ck 0 $? "M1 valid card semantic mint"
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null; ck 0 $? "M1 valid card live mint"
out_vc="$(bash "$RUN" attest verify-chain 2>&1)"; ck 0 $? "M1 initial verify-chain ok"
has "$out_vc" '^chain: OK ' "M1 initial chain OK"

SNAP="$(mktemp -d)"
rp_stage="$SB/.flow/attestations/semantic_gate/stage-05-contract.receipt"
rp_card="$SB/.flow/attestations/semantic_gate/card-C-001.receipt"
rp_live="$SB/.flow/attestations/live_verify/card-C-001.receipt"
rp_chain="$SB/.flow/attestations/chain.log"
ap_live="$SB/.flow/attestations/live_verify/card-C-001.attempt"
cp "$rp_stage" "$SNAP/stage.receipt"
cp "$rp_card" "$SNAP/card.receipt"
cp "$rp_live" "$SNAP/live.receipt"
cp "$rp_chain" "$SNAP/chain.log"

out="$(bash "$RUN" attest semantic --stage 05-contract --revision bogus_nonexistent_ref --owner bin/owner_semantic_stage.txt 2>&1)"; rc=$?
ck 2 "$rc" "M1 stage bogus revision exit 2"
has "$out" 'FAIL: bad revision' "M1 stage bogus revision message"
ck_same_bytes "$SNAP/stage.receipt" "$rp_stage" "M1 stage receipt unchanged on bogus rev"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M1 chain unchanged on stage bogus rev"
out_st="$(bash "$RUN" attest status 05-contract 2>/dev/null)"
has "$out_st" '^semantic_gate stage 05-contract: current$' "M1 stage still current after bogus rev"

out="$(bash "$RUN" attest semantic --card C-001 --base bogus_base --revision HEAD --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
ck 2 "$rc" "M1 card bogus base exit 2"
has "$out" 'FAIL: bad base' "M1 card bogus base message"
ck_same_bytes "$SNAP/card.receipt" "$rp_card" "M1 card receipt unchanged on bogus base"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M1 chain unchanged on card bogus base"
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^semantic_gate card C-001: current$' "M1 card still current after bogus base"

out="$(bash "$RUN" attest semantic --card C-001 --base "$base_m1" --revision bogus_rev --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
ck 2 "$rc" "M1 card bogus revision exit 2"
has "$out" 'FAIL: bad revision' "M1 card bogus revision message"
ck_same_bytes "$SNAP/card.receipt" "$rp_card" "M1 card receipt unchanged on bogus rev"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M1 chain unchanged on card bogus rev"

out="$(bash "$RUN" attest semantic --card C-001 --base bogus1 --revision bogus2 --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
ck 2 "$rc" "M1 card both bogus exit 2"
has "$out" 'FAIL: bad base' "M1 card both bogus reports bad base"
if printf '%s' "$out" | grep -q 'base must differ from --revision'; then
  echo "  FAIL [M1 card both bogus emitted misleading base-must-differ message]"; fail=$((fail+1))
else
  echo "  ok   [M1 card both bogus avoids misleading base-must-differ message]"; pass=$((pass+1))
fi
ck_same_bytes "$SNAP/card.receipt" "$rp_card" "M1 card receipt unchanged on both bogus"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M1 chain unchanged on both bogus"

out="$(bash "$RUN" attest semantic --card C-001 --base -n --revision HEAD --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
ck 2 "$rc" "M1 card leading-dash --base -n exit 2"
has "$out" 'FAIL: bad base' "M1 card leading-dash --base -n message"
ck_same_bytes "$SNAP/card.receipt" "$rp_card" "M1 card receipt unchanged on --base -n"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M1 chain unchanged on --base -n"

out="$(bash "$RUN" attest semantic --stage 05-contract --revision -n --owner bin/owner_semantic_stage.txt 2>&1)"; rc=$?
ck 2 "$rc" "M1 stage leading-dash --revision -n exit 2"
has "$out" 'FAIL: bad revision' "M1 stage leading-dash --revision -n message"
ck_same_bytes "$SNAP/stage.receipt" "$rp_stage" "M1 stage receipt unchanged on --revision -n"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M1 chain unchanged on stage --revision -n"

out="$(bash "$RUN" attest semantic --card C-001 --base "$base_m1" --revision -n --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
ck 2 "$rc" "M1 card leading-dash --revision -n exit 2"
has "$out" 'FAIL: bad revision' "M1 card leading-dash --revision -n message"
ck_same_bytes "$SNAP/card.receipt" "$rp_card" "M1 card receipt unchanged on card --revision -n"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M1 chain unchanged on card --revision -n"

out="$(bash "$RUN" attest live-verify C-001 --revision bogus_ref --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 2 "$rc" "M1 live bogus revision exit 2"
has "$out" 'FAIL: bad revision' "M1 live bogus revision message"
ck_same_bytes "$SNAP/live.receipt" "$rp_live" "M1 live receipt unchanged on bogus rev"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M1 chain unchanged on live bogus rev"
if [ ! -e "$ap_live" ]; then
  echo "  ok   [M1 no .attempt file created on live bogus rev]"; pass=$((pass+1))
else
  echo "  FAIL [M1 unexpected .attempt file created on live bogus rev]"; fail=$((fail+1))
fi
out_vc="$(bash "$RUN" attest verify-chain 2>&1)"; ck 0 $? "M1 verify-chain still ok after invalid calls"
rm -rf "$SNAP" "$SB"

# M2a: shallow clone (--depth=1) truncating base fails closed and preserves existing receipt + chain.log
setup_repo
truncated_base="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'shallow1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm m2a_code
bash "$RUN" attest semantic --card C-001 --base "$truncated_base" --revision HEAD --owner bin/owner_semantic_card.txt >/dev/null; ck 0 $? "M2a valid mint before shallow clone"
SHALLOW="${SB}-shallow-m2a"
SNAP="$(mktemp -d)"
rm -rf "$SHALLOW"
git clone --no-local --depth=1 -q "$SB" "$SHALLOW"
ck 0 $? "M2a shallow clone depth=1 succeeds"
cp -R "$SB/.flow" "$SHALLOW/.flow"
if git -C "$SHALLOW" cat-file -e "${truncated_base}^{commit}" 2>/dev/null; then
  ck 1 0 "M2a shallow clone actually truncated base"
else
  ck 0 0 "M2a shallow clone actually truncated base"
fi
cp "$SHALLOW/.flow/attestations/semantic_gate/card-C-001.receipt" "$SNAP/card.receipt"
cp "$SHALLOW/.flow/attestations/chain.log" "$SNAP/chain.log"
export FLOW_PROJECT_ROOT="$SHALLOW"
out="$(bash "$RUN" attest semantic --card C-001 --base "$truncated_base" --revision HEAD --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
if [ "$rc" -ne 0 ]; then
  echo "  ok   [M2a shallow clone truncated base fails closed rc=$rc]"; pass=$((pass+1))
else
  echo "  FAIL [M2a shallow clone truncated base unexpectedly succeeded]"; fail=$((fail+1))
fi
ck_same_bytes "$SNAP/card.receipt" "$SHALLOW/.flow/attestations/semantic_gate/card-C-001.receipt" "M2a shallow clone card receipt unchanged"
ck_same_bytes "$SNAP/chain.log" "$SHALLOW/.flow/attestations/chain.log" "M2a shallow clone chain unchanged"
rm -rf "$SHALLOW" "$SNAP" "$SB"

# M2b & M2c: fault-injected git shim (diff-tree, ls-tree in diff loop, cat-file blob) stops mint & preserves receipts
setup_repo
# Instrument semantic producer to touch an external marker file if invoked
cat > "$SB/bin/semantic_owner.sh" <<'EOS'
#!/usr/bin/env bash
set -u
if [ -n "${TEST_PRODUCER_MARKER:-}" ]; then : > "$TEST_PRODUCER_MARKER"; fi
fp=""; while [ $# -gt 0 ]; do case "$1" in --subject-fingerprint) shift; fp="${1:-}";; esac; shift 2>/dev/null || true; done
printf 'schema: flow-semantic-result/v1\nsubject_fingerprint: %s\nverdict: pass\ncritical_count: 0\nhigh_count: 0\nevidence_ref: none\n' "$fp"
EOS
chmod +x "$SB/bin/semantic_owner.sh"
git -C "$SB" add bin/semantic_owner.sh && git -C "$SB" commit -qm m2_instrument_producer
base_m2="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'm2\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm m2_code
bash "$RUN" attest semantic --card C-001 --base "$base_m2" --revision HEAD --owner bin/owner_semantic_card.txt >/dev/null; ck 0 $? "M2 initial valid card semantic mint"
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null; ck 0 $? "M2 initial valid card live mint"

SNAP="$(mktemp -d)"
SHIMD="$(mktemp -d)"
MARK="$SNAP/producer.ran"
rp_card="$SB/.flow/attestations/semantic_gate/card-C-001.receipt"
rp_live="$SB/.flow/attestations/live_verify/card-C-001.receipt"
rp_chain="$SB/.flow/attestations/chain.log"
ap_live="$SB/.flow/attestations/live_verify/card-C-001.attempt"
cp "$rp_card" "$SNAP/card.receipt"
cp "$rp_live" "$SNAP/live.receipt"
cp "$rp_chain" "$SNAP/chain.log"

REAL_GIT="$(command -v git)"
cat > "$SHIMD/git" <<EOF
#!/usr/bin/env bash
sub=""
next_arg=""
skip=0
for arg in "\$@"; do
  if [ "\$skip" -eq 1 ]; then
    skip=0
    continue
  fi
  if [ -z "\$sub" ]; then
    case "\$arg" in
      -C|-c|--git-dir|--work-tree) skip=1; continue ;;
      -*) continue ;;
      *) sub="\$arg" ;;
    esac
  elif [ -z "\$next_arg" ]; then
    next_arg="\$arg"
    break
  fi
done
case "\${TEST_GIT_FAULT:-}" in
  diff-tree)
    [ "\$sub" = "diff-tree" ] && exit 128
    ;;
  ls-tree-diff)
    if [ "\$sub" = "ls-tree" ]; then
      for arg in "\$@"; do
        [ "\$arg" = "src/app.py" ] && exit 128
      done
    fi
    ;;
  cat-file-blob)
    [ "\$sub" = "cat-file" ] && [ "\$next_arg" = "blob" ] && exit 128
    ;;
  cat-file-cmd-blob)
    if [ "\$sub" = "cat-file" ] && [ "\$next_arg" = "blob" ]; then
      for arg in "\$@"; do
        [ "\$arg" = "\${TEST_FAIL_BLOB:-}" ] && exit 128
      done
    fi
    ;;
esac
exec "$REAL_GIT" "\$@"
EOF
chmod +x "$SHIMD/git"

# Fault 1: git diff-tree exits 128 while base & revision resolve cleanly
rm -f "$MARK"
out="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=diff-tree TEST_PRODUCER_MARKER="$MARK" \
  bash "$RUN" attest semantic --card C-001 --base "$base_m2" --revision HEAD --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
ck 1 "$rc" "M2b diff-tree failure exits 1"
has "$out" 'FAIL: fingerprint' "M2b diff-tree failure reports FAIL: fingerprint"
if [ ! -e "$MARK" ]; then
  echo "  ok   [M2b diff-tree failure skips producer execution]"; pass=$((pass+1))
else
  echo "  FAIL [M2b diff-tree failure still executed producer]"; fail=$((fail+1))
fi
ck_same_bytes "$SNAP/card.receipt" "$rp_card" "M2b diff-tree failure preserves card receipt"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M2b diff-tree failure preserves chain.log"

# Fault 2: git ls-tree exits 128 inside diff-tree loop while owner ls-tree & diff-tree succeed
rm -f "$MARK"
out="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=ls-tree-diff TEST_PRODUCER_MARKER="$MARK" \
  bash "$RUN" attest semantic --card C-001 --base "$base_m2" --revision HEAD --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
ck 1 "$rc" "M2b ls-tree loop failure exits 1"
has "$out" 'FAIL: fingerprint' "M2b ls-tree loop failure reports FAIL: fingerprint"
if [ ! -e "$MARK" ]; then
  echo "  ok   [M2b ls-tree loop failure skips producer execution]"; pass=$((pass+1))
else
  echo "  FAIL [M2b ls-tree loop failure still executed producer]"; fail=$((fail+1))
fi
ck_same_bytes "$SNAP/card.receipt" "$rp_card" "M2b ls-tree loop failure preserves card receipt"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M2b ls-tree loop failure preserves chain.log"

# Fault 3a: git cat-file blob fails during live-verify (oracle materialize fails before .attempt)
out="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=cat-file-blob \
  bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 1 "$rc" "M2c cat-file blob failure (oracle) exits 1"
has "$out" 'FAIL: materialize' "M2c cat-file blob failure (oracle) message"
ck_same_bytes "$SNAP/live.receipt" "$rp_live" "M2c cat-file blob failure (oracle) preserves live receipt"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M2c cat-file blob failure (oracle) preserves chain.log"
if [ ! -e "$ap_live" ]; then
  echo "  ok   [M2c zero .attempt file after oracle cat-file failure]"; pass=$((pass+1))
else
  echo "  FAIL [M2c leftover .attempt file after oracle cat-file failure]"; fail=$((fail+1))
fi

# Fault 3b: git cat-file blob fails specifically on command blob (after oracle materializes, before .attempt)
cmd_blob_oid="$(git -C "$SB" rev-parse --verify HEAD:bin/live_probe.sh | tr -d '\r\n')"
out="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=cat-file-cmd-blob TEST_FAIL_BLOB="$cmd_blob_oid" \
  bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 1 "$rc" "M2c cat-file blob failure (command) exits 1"
has "$out" 'FAIL: materialize command' "M2c cat-file blob failure (command) message"
ck_same_bytes "$SNAP/live.receipt" "$rp_live" "M2c cat-file blob failure (command) preserves live receipt"
ck_same_bytes "$SNAP/chain.log" "$rp_chain" "M2c cat-file blob failure (command) preserves chain.log"
if [ ! -e "$ap_live" ]; then
  echo "  ok   [M2c zero .attempt file after command cat-file failure]"; pass=$((pass+1))
else
  echo "  FAIL [M2c leftover .attempt file after command cat-file failure]"; fail=$((fail+1))
fi
rm -rf "$SHIMD" "$SNAP" "$SB"

# M3: positive controls (added+modified+deleted diff, card-only commit, stage & live mints)
setup_repo
mkdir -p "$SB/src"
printf 'keep v1\n' > "$SB/src/modified.txt"
printf 'remove me\n' > "$SB/src/deleted.txt"
git -C "$SB" add -A && git -C "$SB" commit -qm m3_seed
base_m3="$(git -C "$SB" rev-parse HEAD)"
printf 'keep v2\n' > "$SB/src/modified.txt"
printf 'brand new\n' > "$SB/src/added.txt"
git -C "$SB" rm -q src/deleted.txt
git -C "$SB" add -A && git -C "$SB" commit -qm m3_add_mod_del
out="$(bash "$RUN" attest semantic --card C-001 --base "$base_m3" --revision HEAD --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
ck 0 "$rc" "M3 card semantic mint with added+modified+deleted files"
has "$out" 'verdict=pass' "M3 card semantic verdict pass"
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^semantic_gate card C-001: current$' "M3 card semantic current with deleted file"
out_vc="$(bash "$RUN" attest verify-chain 2>&1)"; ck 0 $? "M3 verify-chain OK"
has "$out_vc" '^chain: OK ' "M3 chain OK output"
# Out-of-scope commit keeps semantic_gate current
printf 'unrelated doc\n' > "$SB/README.md"
git -C "$SB" add README.md && git -C "$SB" commit -qm m3_out_of_scope
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^semantic_gate card C-001: current$' "M3 out-of-scope commit keeps added+modified+deleted receipt current"

# Card-only commit (cards/C-001.md changed in base..head, zero other files)
base_m3_card="$(git -C "$SB" rev-parse HEAD)"
awk '{sub(/^\(empty until done\)$/, "$ echo m3-pass -> 0 PASS"); print}' "$SB/cards/C-001.md" > "$SB/cards/C-001.md.tmp" \
  && mv "$SB/cards/C-001.md.tmp" "$SB/cards/C-001.md"
git -C "$SB" add cards/C-001.md && git -C "$SB" commit -qm m3_card_only
out="$(bash "$RUN" attest semantic --card C-001 --base "$base_m3_card" --revision HEAD --owner bin/owner_semantic_card.txt 2>&1)"; rc=$?
ck 0 "$rc" "M3 card-only semantic mint succeeds"
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^semantic_gate card C-001: current$' "M3 card-only semantic status current"

# Stage semantic_gate and card live_verify valid mints
out="$(bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt 2>&1)"; rc=$?
ck 0 "$rc" "M3 stage semantic valid mint"
out_st="$(bash "$RUN" attest status 05-contract 2>/dev/null)"
has "$out_st" '^semantic_gate stage 05-contract: current$' "M3 stage semantic status current"
out="$(bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 0 "$rc" "M3 card live_verify valid mint"
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^live_verify card C-001: current$' "M3 card live_verify status current"
out_vc="$(bash "$RUN" attest verify-chain 2>&1)"; ck 0 $? "M3 final verify-chain OK"
rm -rf "$SB"

echo "N) _att_risk_fingerprint fail-closed & parity regressions"
make_hash_object_shim() {
  SHIMD="$(mktemp -d)"
  REAL_GIT="$(command -v git)"
  cat > "$SHIMD/git" <<EOF
#!/usr/bin/env bash
sub=""
has_stdin=0
skip=0
for arg in "\$@"; do
  if [ "\$skip" -eq 1 ]; then
    skip=0
    continue
  fi
  if [ -z "\$sub" ]; then
    case "\$arg" in
      -C|-c|--git-dir|--work-tree) skip=1; continue ;;
      -*) continue ;;
      *) sub="\$arg" ;;
    esac
  else
    [ "\$arg" = "--stdin" ] && has_stdin=1
  fi
done
if [ "\${TEST_GIT_FAULT:-}" = "hash-object-stdin" ] && [ "\$sub" = "hash-object" ] && [ "\$has_stdin" -eq 1 ]; then
  exit 128
fi
exec "$REAL_GIT" "\$@"
EOF
  chmod +x "$SHIMD/git"
}

setup_auto_ready_repo() {
  setup_repo
  printf '# C-001\nstatus: todo\ndeps: none\nimplements: none\nrisk: standard\nrisk-reason: ordinary feature work\nrisk-ack: none\n## Scope\none\n## Allowed files\nbin/\n## Verify\n- [x] true\n## Done-evidence\ncli runs\n## Evidence\n$ curl https://app.internal/healthz -> 200 PASS\n' > "$SB/cards/C-001.md"
  git -C "$SB" add cards/C-001.md && git -C "$SB" commit -qm "ready_c001"
  base_n="$(git -C "$SB" rev-parse HEAD)"
  mkdir -p "$SB/src"; printf 'n_v1\n' > "$SB/src/app.py"
  git -C "$SB" add -A && git -C "$SB" commit -qm "n_code"
  bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null
  bash "$RUN" attest semantic --card C-001 --base "$base_n" --revision HEAD --owner bin/owner_semantic_card.txt >/dev/null
  bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null
}

# N1: hash-object --stdin fault during flow auto activation exits 1, writes no auto-state, releases auto-policy lock
setup_auto_ready_repo
make_hash_object_shim
out="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" auto 2>&1)"; rc=$?
ck 1 "$rc" "N1 auto exits 1 on hash-object --stdin failure"
has "$out" 'FAIL: could not compute risk fingerprint' "N1 auto prints risk fingerprint error"
if [ ! -e "$SB/.flow/auto-state" ]; then
  echo "  ok   [N1 no .flow/auto-state created on failure]"; pass=$((pass+1))
else
  echo "  FAIL [N1 unexpected .flow/auto-state created on failure]"; fail=$((fail+1))
fi
if [ ! -e "$SB/.flow/locks/auto-policy.lock.d" ]; then
  echo "  ok   [N1 auto-policy lock released on failure]"; pass=$((pass+1))
else
  echo "  FAIL [N1 auto-policy lock held after failure]"; fail=$((fail+1))
fi
out="$(bash "$RUN" auto 2>&1)"; rc=$?
ck 0 "$rc" "N1 subsequent normal flow auto succeeds"
has "$out" 'PASS: auto ACTIVE' "N1 subsequent normal flow auto ACTIVE"
SNAP="$(mktemp -d)"
cp "$SB/.flow/auto-state" "$SNAP/auto-state"
out="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" auto 2>&1)"; rc=$?
ck 1 "$rc" "N1 refresh under hash-object fault exits 1"
ck_same_bytes "$SNAP/auto-state" "$SB/.flow/auto-state" "N1 refresh failure does not clobber existing auto-state"
if [ ! -e "$SB/.flow/locks/auto-policy.lock.d" ]; then
  echo "  ok   [N1 auto-policy lock released on refresh failure]"; pass=$((pass+1))
else
  echo "  FAIL [N1 auto-policy lock held after refresh failure]"; fail=$((fail+1))
fi
rm -rf "$SNAP" "$SHIMD" "$SB"

# N2: after valid flow auto activation, hash-object --stdin fault marks auto STALE and blocks check / card done
setup_auto_ready_repo
make_hash_object_shim
bash "$RUN" auto >/dev/null; ck 0 $? "N2 initial flow auto succeeds"
out_st="$(bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: ACTIVE$' "N2 auto initially ACTIVE"

out_st_fault="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" attest status 2>/dev/null)"
has "$out_st_fault" '^auto: STALE$' "N2 hash-object fault reports auto: STALE"
out_chk="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "N2 check C-001 fails closed under hash-object fault"
has "$out_chk" 'BLOCK: auto state is STALE' "N2 check C-001 blocks on STALE auto state"
out_done="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 1 "$rc" "N2 card done C-001 fails closed under hash-object fault"
has "$out_done" 'BLOCK: auto state is STALE' "N2 card done C-001 blocks on STALE auto state"
c001_st="$(grep -m1 '^status:' "$SB/cards/C-001.md" | awk '{print $2}' | tr -d '\r')"
ck "todo" "$c001_st" "N2 C-001 remains todo when card done blocked"

# N3: poisoned .flow/auto-state (git-sha1:0 / git-sha256:0) fails closed as STALE both with working and failing hash-object
awk '{sub(/^risk_fingerprint: .*/, "risk_fingerprint: git-sha1:0"); print}' "$SB/.flow/auto-state" > "$SB/.flow/auto-state.tmp" \
  && mv "$SB/.flow/auto-state.tmp" "$SB/.flow/auto-state"
out_st="$(bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: STALE$' "N3 poisoned git-sha1:0 is STALE when hash-object works"
out_chk="$(bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "N3 poisoned git-sha1:0 check C-001 exits 1 when hash-object works"
has "$out_chk" 'BLOCK: auto state is STALE' "N3 poisoned git-sha1:0 check blocks STALE when hash-object works"

out_st="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: STALE$' "N3 poisoned git-sha1:0 is STALE when hash-object fails (no 0==0 collision)"
out_chk="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "N3 poisoned git-sha1:0 check C-001 exits 1 when hash-object fails"
has "$out_chk" 'BLOCK: auto state is STALE' "N3 poisoned git-sha1:0 check blocks STALE when hash-object fails"
out_done="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 1 "$rc" "N3 poisoned git-sha1:0 card done C-001 exits 1 when hash-object fails"
has "$out_done" 'BLOCK: auto state is STALE' "N3 poisoned git-sha1:0 card done blocks STALE when hash-object fails"

printf '# C-002\nstatus: todo\ndeps: none\nimplements: none\nrisk: standard\nrisk-reason: added card\nrisk-ack: none\n## Scope\ntwo\n## Allowed files\nbin/\n## Verify\n- [ ] true\n## Done-evidence\ncli runs\n## Evidence\n(empty until done)\n' > "$SB/cards/C-002.md"
git -C "$SB" add cards/C-002.md && git -C "$SB" commit -qm "n3_add_c002"
out_st="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: STALE$' "N3 poisoned git-sha1:0 stays STALE after adding C-002 under hash-object fault"
out_chk="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "N3 poisoned git-sha1:0 check C-001 exits 1 after adding C-002 under hash-object fault"
has "$out_chk" 'BLOCK: auto state is STALE' "N3 poisoned git-sha1:0 check blocks STALE after adding C-002"

awk '{sub(/^risk_fingerprint: .*/, "risk_fingerprint: git-sha256:0"); print}' "$SB/.flow/auto-state" > "$SB/.flow/auto-state.tmp" \
  && mv "$SB/.flow/auto-state.tmp" "$SB/.flow/auto-state"
out_st="$(bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: STALE$' "N3 poisoned git-sha256:0 is STALE when hash-object works"
out_st_f="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" attest status 2>/dev/null)"
has "$out_st_f" '^auto: STALE$' "N3 poisoned git-sha256:0 is STALE when hash-object fails"
out_chk="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-stdin bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "N3 poisoned git-sha256:0 check C-001 exits 1"
has "$out_chk" 'BLOCK: auto state is STALE' "N3 poisoned git-sha256:0 check blocks STALE"
rm -rf "$SHIMD" "$SB"

# N4: positive control & exact digest parity — valid git-sha1:<40-hex>, ACTIVE, check pass, STALE on risk-reason edit or new card
setup_auto_ready_repo
out="$(bash "$RUN" auto 2>&1)"; rc=$?
ck 0 "$rc" "N4 normal flow auto exits 0"
rfp_line="$(grep -m1 '^risk_fingerprint: ' "$SB/.flow/auto-state" | tr -d '\r')"
actual_rfp="${rfp_line#risk_fingerprint: }"
has "$actual_rfp" '^git-sha1:[0-9a-f]{40}$' "N4 auto-state writes valid git-sha1:<40-hex> risk_fingerprint"
expect_oid_1="$(printf 'C-001|standard|ordinary feature work|none\n' | git -C "$SB" hash-object --stdin | tr -d '\r\n')"
ck "git-sha1:${expect_oid_1}" "$actual_rfp" "N4 1-card risk_fingerprint byte-identical to canonical digest"
out_st="$(bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: ACTIVE$' "N4 attest status reports auto: ACTIVE"
bash "$RUN" check C-001 >/dev/null 2>&1; ck 0 $? "N4 check C-001 passes when receipts current and auto ACTIVE"

awk '{sub(/^risk-reason: .*/, "risk-reason: updated feature reason"); print}' "$SB/cards/C-001.md" > "$SB/cards/C-001.md.tmp" \
  && mv "$SB/cards/C-001.md.tmp" "$SB/cards/C-001.md"
git -C "$SB" add cards/C-001.md && git -C "$SB" commit -qm "n4_edit_risk_reason"
out_st="$(bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: STALE$' "N4 mutating risk-reason transitions auto to STALE"
out_chk="$(bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "N4 check C-001 blocks after risk-reason mutation"
has "$out_chk" 'BLOCK: auto state is STALE' "N4 check C-001 reports STALE after risk-reason mutation"

bash "$RUN" auto >/dev/null; ck 0 $? "N4 refresh auto after risk-reason edit"
out_st="$(bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: ACTIVE$' "N4 auto ACTIVE after refresh"

printf '# C-002\nstatus: todo\ndeps: none\nimplements: none\nrisk: standard\nrisk-reason: second card\nrisk-ack: none\n## Scope\ntwo\n## Allowed files\nbin/\n## Verify\n- [ ] true\n## Done-evidence\ncli runs\n## Evidence\n(empty until done)\n' > "$SB/cards/C-002.md"
git -C "$SB" add cards/C-002.md && git -C "$SB" commit -qm "n4_add_c002"
out_st="$(bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: STALE$' "N4 adding C-002 transitions auto to STALE"
out_chk="$(bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "N4 check C-001 blocks after adding C-002"
has "$out_chk" 'BLOCK: auto state is STALE' "N4 check C-001 reports STALE after adding C-002"

bash "$RUN" auto >/dev/null; ck 0 $? "N4 refresh auto with 2 cards"
rfp_line2="$(grep -m1 '^risk_fingerprint: ' "$SB/.flow/auto-state" | tr -d '\r')"
actual_rfp2="${rfp_line2#risk_fingerprint: }"
expect_oid_2="$(printf 'C-001|standard|updated feature reason|none\nC-002|standard|second card|none\n' | git -C "$SB" hash-object --stdin | tr -d '\r\n')"
ck "git-sha1:${expect_oid_2}" "$actual_rfp2" "N4 2-card risk_fingerprint byte-identical to canonical digest"
out_st="$(bash "$RUN" attest status 2>/dev/null)"
has "$out_st" '^auto: ACTIVE$' "N4 auto ACTIVE after 2-card refresh"
rm -rf "$SB"

echo "O) live_verify .attempt marker preservation on post-run hash/write faults (no false PASS from stale pass receipt)"
not_has() { if printf '%s' "$1" | grep -qE "$2"; then echo "  FAIL [$3]"; fail=$((fail+1)); else echo "  ok   [$3]"; pass=$((pass+1)); fi; }

ck_live_lock_released() { # $1 label
  if [ ! -e "$SB/.flow/locks/subj-C-001-live_verify.lock.d" ] &&
     [ ! -e "$SB/.flow/locks/subj-live_verify-C-001.lock.d" ]; then
    echo "  ok   [$1]"; pass=$((pass+1))
  else
    echo "  FAIL [$1] live_verify lock still held"; fail=$((fail+1))
  fi
}

make_result_hash_git_shim() {
  SHIMD="$(mktemp -d)"
  REAL_GIT="$(command -v git)"
  cat > "$SHIMD/git" <<EOF
#!/usr/bin/env bash
sub=""
has_stdin=0
has_nofilters=0
skip=0
for arg in "\$@"; do
  if [ "\$skip" -eq 1 ]; then
    skip=0
    continue
  fi
  if [ -z "\$sub" ]; then
    case "\$arg" in
      -C|-c|--git-dir|--work-tree) skip=1; continue ;;
      -*) continue ;;
      *) sub="\$arg" ;;
    esac
  else
    case "\$arg" in
      --stdin) has_stdin=1 ;;
      --no-filters) has_nofilters=1 ;;
    esac
  fi
done
if [ "\${TEST_GIT_FAULT:-}" = "hash-object-result" ] && [ "\$sub" = "hash-object" ] && [ "\$has_stdin" -eq 1 ] && [ "\$has_nofilters" -eq 0 ]; then
  tmpin="\$(mktemp "\${TMPDIR:-/tmp}/gitshim.XXXXXX")"
  cat > "\$tmpin"
  first7="\$(head -c 7 "\$tmpin" 2>/dev/null || true)"
  if [ "\$first7" = "result|" ]; then
    rm -f "\$tmpin"
    exit 128
  fi
  "$REAL_GIT" "\$@" < "\$tmpin"
  rc=\$?
  rm -f "\$tmpin"
  exit "\$rc"
fi
exec "$REAL_GIT" "\$@"
EOF
  chmod +x "$SHIMD/git"
}

make_receipt_mv_shim() {
  MVSHIM="$(mktemp -d)"
  REAL_MV="$(command -v mv)"
  cat > "$MVSHIM/mv" <<EOF
#!/usr/bin/env bash
last=""
for arg in "\$@"; do
  last="\$arg"
done
if [ "\${TEST_MV_FAULT:-}" = "receipt-write" ]; then
  case "\$last" in
    *.receipt) exit 1 ;;
  esac
fi
exec "$REAL_MV" "\$@"
EOF
  chmod +x "$MVSHIM/mv"
}

FAKE_LIVE="$(mktemp -d)"
SNAP="$(mktemp -d)"
make_result_hash_git_shim
make_receipt_mv_shim

# Isolate system/global gitconfig (e.g. hosted runner Git LFS filters) for deterministic handoff-evidence.
ORIG_O_NOSYS="${GIT_CONFIG_NOSYSTEM-__UNSET__}"
ORIG_O_GLOBAL="${GIT_CONFIG_GLOBAL-__UNSET__}"
o_git_cfg="$FAKE_LIVE/test.gitconfig"
: > "$o_git_cfg"
if command -v cygpath >/dev/null 2>&1; then o_git_cfg="$(cygpath -m "$o_git_cfg")"; fi
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$o_git_cfg"
unset GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
export TEST_FAKE_LIVE_DIR="$FAKE_LIVE"

setup_repo
printf '# C-001\nstatus: todo\ndeps: none\nimplements: none\nrisk: standard\nrisk-reason: ordinary feature work\nrisk-ack: none\n## Scope\none\n## Allowed files\nsrc/\n## Verify\n- [x] true\n## Done-evidence\ncli runs\n## Evidence\n$ curl https://app.internal/healthz -> 200 PASS\n' > "$SB/cards/C-001.md"
printf '# C-002\nstatus: todo\ndeps: C-001\nimplements: none\nrisk: standard\nrisk-reason: downstream card\nrisk-ack: none\n## Scope\ntwo\n## Allowed files\nlib/\n## Verify\n- [ ] true\n## Done-evidence\ncli runs\n## Evidence\n(empty until done)\n' > "$SB/cards/C-002.md"

cat > "$SB/bin/live_oracle.sh" <<'EOS'
#!/usr/bin/env bash
set -u
rev=""
while [ $# -gt 0 ]; do
  case "$1" in
    --subject-revision) shift; rev="${1:-}" ;;
  esac
  shift 2>/dev/null || true
done
if [ -n "${TEST_FAKE_LIVE_DIR:-}" ]; then
  printf 'ran\n' > "$TEST_FAKE_LIVE_DIR/oracle.ran"
  if [ -f "$TEST_FAKE_LIVE_DIR/oracle.oid" ]; then
    cat "$TEST_FAKE_LIVE_DIR/oracle.oid"
  else
    printf '%s\n' "$rev"
  fi
  if [ -f "$TEST_FAKE_LIVE_DIR/oracle.rc" ]; then
    exit "$(cat "$TEST_FAKE_LIVE_DIR/oracle.rc")"
  fi
  exit 0
fi
printf '%s\n' "$rev"
EOS

cat > "$SB/bin/live_probe.sh" <<'EOS'
#!/usr/bin/env bash
set -u
if [ -n "${TEST_FAKE_LIVE_DIR:-}" ]; then
  printf 'ran\n' > "$TEST_FAKE_LIVE_DIR/probe.ran"
  if [ -f "$TEST_FAKE_LIVE_DIR/probe.rc" ]; then
    exit "$(cat "$TEST_FAKE_LIVE_DIR/probe.rc")"
  fi
fi
exit 0
EOS
chmod +x "$SB/bin/live_oracle.sh" "$SB/bin/live_probe.sh"
git -C "$SB" add -A && git -C "$SB" commit -qm "o_setup"
base_o="$(git -C "$SB" rev-parse HEAD)"
mkdir -p "$SB/src"; printf 'o_v1\n' > "$SB/src/app.py"
git -C "$SB" add -A && git -C "$SB" commit -qm "o_code"

bash "$RUN" attest semantic --stage 05-contract --revision HEAD --owner bin/owner_semantic_stage.txt >/dev/null; ck 0 $? "O setup stage 05 semantic pass"
bash "$RUN" attest semantic --card C-001 --base "$base_o" --revision HEAD --owner bin/owner_semantic_card.txt >/dev/null; ck 0 $? "O setup card C-001 semantic pass"
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null; ck 0 $? "O setup initial live-verify pass"
[ -f "$FAKE_LIVE/oracle.ran" ] && [ -f "$FAKE_LIVE/probe.ran" ]; ck 0 $? "O setup oracle and probe markers ran"
bash "$RUN" auto >/dev/null; ck 0 $? "O setup flow auto active"
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^auto: ACTIVE$' "O setup auto is ACTIVE"
has "$out_st" '^live_verify card C-001: current$' "O setup live_verify initially current"

rp_live="$SB/.flow/attestations/live_verify/card-C-001.receipt"
rp_chain="$SB/.flow/attestations/chain.log"
ap_live="$SB/.flow/attestations/live_verify/card-C-001.attempt"

# O1a: todo card attempting card done after failed probe rerun + post-run result| hash-object fault
rm -f "$FAKE_LIVE/oracle.ran" "$FAKE_LIVE/probe.ran" "$FAKE_LIVE/oracle.oid" "$FAKE_LIVE/oracle.rc"
printf '1\n' > "$FAKE_LIVE/probe.rc"
cp "$rp_live" "$SNAP/o1a_live.receipt"
cp "$rp_chain" "$SNAP/o1a_chain.log"

out="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-result \
  bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 1 "$rc" "O1a failed live-verify + result| hash fault exits 1"
has "$out" 'FAIL: result fp' "O1a prints FAIL: result fp"
not_has "$out" 'PASS: live_verify' "O1a does not print PASS: live_verify"
[ -f "$FAKE_LIVE/oracle.ran" ] && [ -f "$FAKE_LIVE/probe.ran" ]; ck 0 $? "O1a pre-hashes passed and failing probe actually executed"
[ -f "$ap_live" ]; ck 0 $? "O1a preserves card-C-001.attempt on disk"
ck_live_lock_released "O1a releases live_verify subject lock"
ck_same_bytes "$SNAP/o1a_live.receipt" "$rp_live" "O1a old pass receipt untouched on disk (must remain masked by .attempt)"
ck_same_bytes "$SNAP/o1a_chain.log" "$rp_chain" "O1a chain.log untouched on result| hash fault"

out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^live_verify card C-001: blocked-attempt$' "O1a status after Git recovery is blocked-attempt"
not_has "$out_st" '^live_verify card C-001: current$' "O1a status after Git recovery is NOT current"
out_done="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 1 "$rc" "O1a card done C-001 blocked after failed probe + result| hash fault"
has "$out_done" 'BLOCK: live attempt in progress for C-001' "O1a card done reports live attempt in progress"
c001_st="$(grep -m1 '^status:' "$SB/cards/C-001.md" | awk '{print $2}' | tr -d '\r')"
ck "todo" "$c001_st" "O1a C-001 remains status: todo (no false PASS)"

# O1b: done card re-verified after live regression + result| hash fault across check, ready, handoff-evidence, and manual mode
rm -f "$FAKE_LIVE/probe.rc" "$FAKE_LIVE/oracle.ran" "$FAKE_LIVE/probe.ran"
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null; ck 0 $? "O1b healthy live-verify pass clears .attempt"
[ ! -e "$ap_live" ]; ck 0 $? "O1b healthy live-verify removes .attempt"
out_done="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 0 "$rc" "O1b card done C-001 succeeds when live-verify passes"
c001_st="$(grep -m1 '^status:' "$SB/cards/C-001.md" | awk '{print $2}' | tr -d '\r')"
ck "done" "$c001_st" "O1b C-001 is status: done"
out_chk="$(bash "$RUN" check C-001 2>&1)"; ck 0 $? "O1b baseline check C-001 exits 0"
has "$out_chk" 'PASS: C-001 is valid' "O1b baseline check C-001 reports PASS"
out_ev="$(bash "$RUN" handoff-evidence C-001 2>&1)"; ck 0 $? "O1b baseline handoff-evidence exits 0"
has "$out_ev" '"live":"pass"' "O1b baseline handoff-evidence live=pass"
has "$out_ev" '"result":"verified"' "O1b baseline handoff-evidence result=verified"
out_rdy="$(bash "$RUN" ready 2>&1)"; ck 0 $? "O1b baseline flow ready exits 0"
has "$out_rdy" 'BUILDABLE C-002' "O1b baseline flow ready lists C-002 as BUILDABLE"

rm -f "$FAKE_LIVE/oracle.ran" "$FAKE_LIVE/probe.ran"
printf '7\n' > "$FAKE_LIVE/probe.rc"
cp "$rp_live" "$SNAP/o1b_live.receipt"
cp "$rp_chain" "$SNAP/o1b_chain.log"
out="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-result \
  bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 1 "$rc" "O1b regression live-verify + result| hash fault exits 1"
has "$out" 'FAIL: result fp' "O1b prints FAIL: result fp"
[ -f "$FAKE_LIVE/probe.ran" ]; ck 0 $? "O1b failing probe (exit 7) executed"
[ -f "$ap_live" ]; ck 0 $? "O1b .attempt preserved on disk"
ck_live_lock_released "O1b releases live_verify subject lock"
ck_same_bytes "$SNAP/o1b_live.receipt" "$rp_live" "O1b old pass receipt still on disk"

out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^live_verify card C-001: blocked-attempt$' "O1b status reports blocked-attempt"
out_chk="$(bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "O1b check C-001 exits 1 (no false PASS from old receipt)"
has "$out_chk" 'BLOCK: live attempt in progress for C-001' "O1b check C-001 blocks on live attempt in progress"
not_has "$out_chk" '^PASS:' "O1b check C-001 does NOT report PASS"
out_rdy="$(bash "$RUN" ready 2>&1)"; rc=$?
if [ "$rc" -ne 0 ]; then
  echo "  ok   [O1b flow ready exits non-zero ($rc)]"; pass=$((pass+1))
else
  echo "  FAIL [O1b flow ready unexpectedly exited 0]"; fail=$((fail+1))
fi
not_has "$out_rdy" 'BUILDABLE C-002' "O1b flow ready does NOT report C-002 as BUILDABLE"
out_ev="$(bash "$RUN" handoff-evidence C-001 2>&1)"; ck 0 $? "O1b handoff-evidence exits 0"
has "$out_ev" '"live":"interrupted"' "O1b handoff-evidence reports live=interrupted"
has "$out_ev" '"result":"unverified"' "O1b handoff-evidence reports result=unverified"
not_has "$out_ev" '"live":"pass"|"result":"verified"' "O1b handoff-evidence never reports live=pass or result=verified"

bash "$RUN" auto stop >/dev/null; ck 0 $? "O1b auto stop succeeds"
out_chk_man="$(bash "$RUN" check C-001 2>&1)"
has "$out_chk_man" 'WARNING: card C-001 live_verify receipt missing/stale/red' "O1b manual check warns on interrupted live_verify"
out_res_man="$(bash "$RUN" resume --card C-001 2>&1)"
has "$out_res_man" 'WARNING: card C-001 has a live attempt in progress or was interrupted' "O1b manual resume --card warns on interrupted live attempt"
not_has "$out_res_man" 'card C-001 is already done' "O1b manual resume --card does not claim already done"
bash "$RUN" auto >/dev/null; ck 0 $? "O1b re-activate flow auto"

# O1c: oracle revision drift/failure + result| hash fault
rm -f "$FAKE_LIVE/probe.rc" "$FAKE_LIVE/oracle.oid" "$FAKE_LIVE/oracle.rc"
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null; ck 0 $? "O1c restore clean live_verify pass"
bash "$RUN" check C-001 >/dev/null 2>&1; ck 0 $? "O1c check C-001 passes before oracle drift"
rm -f "$FAKE_LIVE/oracle.ran" "$FAKE_LIVE/probe.ran"
printf 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef\n' > "$FAKE_LIVE/oracle.oid"
out="$(PATH="$SHIMD:$PATH" TEST_GIT_FAULT=hash-object-result \
  bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 1 "$rc" "O1c oracle drift + result| hash fault exits 1"
has "$out" 'FAIL: result fp' "O1c prints FAIL: result fp"
[ -f "$FAKE_LIVE/oracle.ran" ] && [ ! -e "$FAKE_LIVE/probe.ran" ]; ck 0 $? "O1c oracle ran and probe was skipped on OID mismatch"
[ -f "$ap_live" ]; ck 0 $? "O1c preserves .attempt on oracle drift + hash fault"
ck_live_lock_released "O1c releases live_verify subject lock"
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^live_verify card C-001: blocked-attempt$' "O1c status after Git recovery is blocked-attempt"
out_chk="$(bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "O1c check C-001 exits 1 after oracle drift + hash fault"
has "$out_chk" 'BLOCK: live attempt in progress for C-001' "O1c check C-001 blocks on live attempt in progress"

# O2: post-execution _att_write_receipt fault in _att_mint_live AND _att_recover_live preserves .attempt and blocks false PASS
rm -f "$FAKE_LIVE/oracle.oid" "$FAKE_LIVE/oracle.rc" "$FAKE_LIVE/probe.rc"
bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt >/dev/null; ck 0 $? "O2 restore clean live_verify pass"
bash "$RUN" check C-001 >/dev/null 2>&1; ck 0 $? "O2 baseline check C-001 passes"

rm -f "$FAKE_LIVE/oracle.ran" "$FAKE_LIVE/probe.ran"
printf '1\n' > "$FAKE_LIVE/probe.rc"
cp "$rp_live" "$SNAP/o2_live.receipt"
out="$(PATH="$MVSHIM:$PATH" TEST_MV_FAULT=receipt-write \
  bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 1 "$rc" "O2 live-verify receipt write failure exits 1"
has "$out" 'FAIL: write receipt' "O2 live-verify prints FAIL: write receipt"
not_has "$out" 'PASS: live_verify' "O2 live-verify does not print PASS: live_verify"
[ -f "$FAKE_LIVE/probe.ran" ]; ck 0 $? "O2 failing probe executed before write receipt fault"
[ -f "$ap_live" ]; ck 0 $? "O2 live-verify preserves card-C-001.attempt on write failure"
ck_live_lock_released "O2 live-verify releases subject lock on write failure"
ck_same_bytes "$SNAP/o2_live.receipt" "$rp_live" "O2 old pass receipt untouched on atomic mv failure"

out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^live_verify card C-001: blocked-attempt$' "O2 status is blocked-attempt after receipt write failure"
out_chk="$(bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "O2 check C-001 exits 1 after receipt write failure"
has "$out_chk" 'BLOCK: live attempt in progress for C-001' "O2 check C-001 blocks on live attempt in progress"
out_ev="$(bash "$RUN" handoff-evidence C-001 2>&1)"
has "$out_ev" '"live":"interrupted"' "O2 handoff-evidence reports live=interrupted"
has "$out_ev" '"result":"unverified"' "O2 handoff-evidence reports result=unverified"

out_rec="$(PATH="$MVSHIM:$PATH" TEST_MV_FAULT=receipt-write \
  bash "$RUN" attest recover C-001 --mark-failed 2>&1)"; rc=$?
ck 1 "$rc" "O2 recover --mark-failed receipt write failure exits 1"
has "$out_rec" 'FAIL: write receipt' "O2 recover prints FAIL: write receipt"
not_has "$out_rec" 'PASS: recovered' "O2 recover does not print PASS: recovered"
[ -f "$ap_live" ]; ck 0 $? "O2 recover preserves card-C-001.attempt when fail receipt write fails"
ck_live_lock_released "O2 recover releases subject lock on write failure"
out_chk="$(bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "O2 check C-001 still exits 1 after failed recover write"
has "$out_chk" 'BLOCK: live attempt in progress for C-001' "O2 check C-001 still blocks on preserved .attempt"

# O3: pre-execution .attempt marker write failure aborts before running oracle or probe
rm -f "$ap_live" && mkdir -p "$ap_live"
rm -f "$FAKE_LIVE/oracle.ran" "$FAKE_LIVE/probe.ran"
out="$(bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 1 "$rc" "O3 .attempt directory collision exits 1"
has "$out" 'FAIL: attempt marker' "O3 prints FAIL: attempt marker"
not_has "$out" 'PASS: live_verify' "O3 does not print PASS: live_verify"
[ ! -e "$FAKE_LIVE/oracle.ran" ] && [ ! -e "$FAKE_LIVE/probe.ran" ]; ck 0 $? "O3 aborts before spawning oracle or probe"
ck_live_lock_released "O3 releases live_verify subject lock"
rmdir "$ap_live"
printf 'pid=99999\nstart=1\nhost=test\n' > "$ap_live"

# O4: clean recovery & positive control lifecycle (blocked-attempt -> recover -> red -> failing rerun red -> healthy rerun current/PASS)
out_rec="$(bash "$RUN" attest recover C-001 --mark-failed 2>&1)"; rc=$?
ck 0 "$rc" "O4 recover --mark-failed exits 0"
has "$out_rec" 'PASS: recovered live attempt for C-001 as fail' "O4 recover prints PASS message"
[ ! -e "$ap_live" ]; ck 0 $? "O4 recover removes card-C-001.attempt"
tr -d '\r' < "$rp_live" | grep -qxF 'verdict: fail'; ck 0 $? "O4 recover writes verdict: fail receipt"
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^live_verify card C-001: red$' "O4 status after recover is red"
out_vc="$(bash "$RUN" attest verify-chain 2>&1)"; ck 0 $? "O4 verify-chain OK after recover"
has "$out_vc" '^chain: OK ' "O4 verify-chain output OK after recover"
out_chk="$(bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "O4 check C-001 exits 1 when live receipt is red"
has "$out_chk" 'BLOCK: card C-001 needs current live_verify pass receipt' "O4 check C-001 blocks on red live receipt"

rm -f "$FAKE_LIVE/oracle.oid" "$FAKE_LIVE/oracle.rc"
printf '2\n' > "$FAKE_LIVE/probe.rc"
out="$(bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 1 "$rc" "O4 normal failing live-verify rerun (exit 2) exits 1"
[ ! -e "$ap_live" ]; ck 0 $? "O4 normal failing live-verify removes .attempt"
tr -d '\r' < "$rp_live" | grep -qxF 'verdict: fail'; ck 0 $? "O4 failing rerun writes verdict: fail"
tr -d '\r' < "$rp_live" | grep -qxF 'result_code: exit:2'; ck 0 $? "O4 failing rerun records result_code: exit:2"
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^live_verify card C-001: red$' "O4 status after failing rerun is red"
out_vc="$(bash "$RUN" attest verify-chain 2>&1)"; ck 0 $? "O4 verify-chain OK after failing rerun"
has "$out_vc" '^chain: OK ' "O4 verify-chain output OK after failing rerun"
bash "$RUN" check C-001 >/dev/null 2>&1; ck 1 $? "O4 check C-001 exits 1 after failing rerun"

rm -f "$FAKE_LIVE/probe.rc" "$FAKE_LIVE/oracle.oid" "$FAKE_LIVE/oracle.rc"
out="$(bash "$RUN" attest live-verify C-001 --revision HEAD --owner bin/owner_live.txt 2>&1)"; rc=$?
ck 0 "$rc" "O4 healthy live-verify rerun exits 0"
has "$out" 'PASS: live_verify C-001 verdict=pass result=exit:0' "O4 healthy rerun prints PASS verdict=pass result=exit:0"
[ ! -e "$ap_live" ]; ck 0 $? "O4 healthy rerun leaves no .attempt"
out_st="$(bash "$RUN" attest status C-001 2>/dev/null)"
has "$out_st" '^live_verify card C-001: current$' "O4 status after healthy rerun is current"
out_vc="$(bash "$RUN" attest verify-chain 2>&1)"; ck 0 $? "O4 verify-chain OK after healthy rerun"
has "$out_vc" '^chain: OK ' "O4 verify-chain output OK after healthy rerun"
out_chk="$(bash "$RUN" check C-001 2>&1)"; ck 0 $? "O4 check C-001 exits 0 after healthy rerun"
has "$out_chk" 'PASS: C-001 is valid' "O4 check C-001 reports PASS"
out_ev="$(bash "$RUN" handoff-evidence C-001 2>&1)"; ck 0 $? "O4 handoff-evidence exits 0 after healthy rerun"
has "$out_ev" '"live":"pass"' "O4 handoff-evidence live=pass"
has "$out_ev" '"result":"verified"' "O4 handoff-evidence result=verified"
out_rdy="$(bash "$RUN" ready 2>&1)"; ck 0 $? "O4 flow ready exits 0 after healthy rerun"
has "$out_rdy" 'BUILDABLE C-002' "O4 flow ready lists C-002 as BUILDABLE"

unset TEST_FAKE_LIVE_DIR
if [ "$ORIG_O_NOSYS" = "__UNSET__" ]; then unset GIT_CONFIG_NOSYSTEM; else export GIT_CONFIG_NOSYSTEM="$ORIG_O_NOSYS"; fi
if [ "$ORIG_O_GLOBAL" = "__UNSET__" ]; then unset GIT_CONFIG_GLOBAL; else export GIT_CONFIG_GLOBAL="$ORIG_O_GLOBAL"; fi
rm -rf "$SHIMD" "$MVSHIM" "$FAKE_LIVE" "$SNAP" "$SB"

echo
echo "RESULT: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
