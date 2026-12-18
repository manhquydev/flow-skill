#!/usr/bin/env bash
# Regression suite for opt-in Vietnamese cold-start & session-switch Next-Card slice
# (`flow.sh status --vi|--next-card` and `flow.sh resume [--card C-NNN] --vi|--next-card`).
# Verifies:
#   A) Baseline default `status`, `resume`, `resume --card`, and `--json` outputs stay unchanged
#   B) Greenfield cold-start (`status --vi`) summarizes in VI, asks <=1 decision, shows 5-field card
#      (`Web đã đổi / Việc tiếp theo / Ai làm / Vì sao / Bằng chứng còn thiếu`)
#   C) Brownfield existing web repo (`status --vi`) detects existing code and points to `assess`
#   D) Mid-planning `02-scope.md` surfaces first unresolved `## Open decisions` item
#   E) Cold-session card takeover (`resume --vi` & `resume --card C-001 --vi`) with no transcript
#   F) Green-tests-only trap on `web` card warns "test xanh không thay được bằng chứng chạy thật"
#   G) Receipt v1: in-scope edit turns `semantic_gate` stale vs out-of-scope commit keeps `semantic_gate` current
#   H) Read-only non-mutation, foreign lock STOP guidance, secret redaction, incompatible flags (exit 2),
#      and clean disable/removal fallback (`FLOW_NEXT_CARD=0` / absent `next_card_vi.sh`).
# Run: bash tests/test_flow_vi_next_card.sh
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
RUN="$ROOT/skills/flow/runner/flow.sh"
unset FLOW_HARNESS_DISABLE FLOW_NEXT_CARD FLOW_NEXT_CARD_DISABLE
export FLOW_LOG_DISABLE=1

pass=0; fail=0
ck()  { if [ "$1" = "$2" ]; then echo "  ok   [$3]"; pass=$((pass+1)); else echo "  FAIL [$3] expected='$1' got='$2'"; fail=$((fail+1)); fi; }
has() { if printf '%s' "$1" | grep -q -- "$2"; then echo "  ok   [$3]"; pass=$((pass+1)); else echo "  FAIL [$3] (missing: $2)"; fail=$((fail+1)); fi; }
no()  { if printf '%s' "$1" | grep -q -- "$2"; then echo "  FAIL [$3] (unexpected: $2)"; fail=$((fail+1)); else echo "  ok   [$3]"; pass=$((pass+1)); fi; }
count_lines() { printf '%s\n' "$1" | grep -c -- "$2" || true; }

SB=""
live_bg_pid=""
clean() {
  if [ -n "${live_bg_pid:-}" ]; then
    kill "$live_bg_pid" 2>/dev/null || true
    wait "$live_bg_pid" 2>/dev/null || true
    live_bg_pid=""
  fi
  [ -n "$SB" ] && [ -d "$SB" ] && rm -rf "$SB"
  unset FLOW_PROJECT_ROOT FLOW_SESSION_ID
}
trap clean EXIT

newsb() {
  clean
  SB="$(mktemp -d)"
  export FLOW_PROJECT_ROOT="$SB"
}

clean_stage() {
  mkdir -p "$SB/flow"
  if [ "$1" = "01-research" ]; then
    printf '# 01-research\n## Gate\n- [x] ok\n## What exists already\n1. A\n2. B\n3. C\n' > "$SB/flow/01-research.md"
  else
    printf '# %s\n## Gate\n- [x] ok\n\nreal content.\n' "$1" > "$SB/flow/$1.md"
  fi
}

create_real_file_symlink() {
  local target="$1" link="$2" py="" wt="" wl=""
  rm -f "$link"
  if command -v cygpath >/dev/null 2>&1; then
    MSYS=winsymlinks:nativestrict ln -s "$target" "$link" 2>/dev/null || true
    if [ ! -L "$link" ]; then
      rm -f "$link"
      wt="$(cygpath -w "$target")"
      wl="$(cygpath -w "$link")"
      MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' cmd /c mklink "$wl" "$wt" >/dev/null 2>&1 || true
    fi
    if [ ! -L "$link" ]; then
      rm -f "$link"
      wt="$(cygpath -w "$target")"
      wl="$(cygpath -w "$link")"
      if command -v python3 >/dev/null 2>&1; then py="python3"
      elif command -v python >/dev/null 2>&1; then py="python"; fi
      if [ -n "$py" ]; then
        "$py" -c 'import os, sys; os.symlink(sys.argv[1], sys.argv[2])' "$wt" "$wl" >/dev/null 2>&1 || true
      fi
    fi
  else
    ln -s "$target" "$link" 2>/dev/null || true
  fi
}

create_real_dir_symlink_or_junction() {
  local target="$1" link="$2" wt="" wl=""
  rm -rf "$link"
  if command -v cygpath >/dev/null 2>&1; then
    wt="$(cygpath -w "$target")"
    wl="$(cygpath -w "$link")"
    MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' cmd /c mklink /J "$wl" "$wt" >/dev/null 2>&1 || true
    if [ ! -L "$link" ]; then
      rm -rf "$link"
      MSYS=winsymlinks:nativestrict ln -s "$target" "$link" 2>/dev/null || true
    fi
  else
    ln -s "$target" "$link" 2>/dev/null || true
  fi
}

echo "A) Greenfield cold-start (status --vi and --next-card)"
newsb
out_vi="$(bash "$RUN" status --vi 2>&1)"; rc_vi=$?
out_nc="$(bash "$RUN" status --next-card 2>&1)"; rc_nc=$?
ck 0 "$rc_vi" "status --vi exits 0 on greenfield"
ck 0 "$rc_nc" "status --next-card exits 0 on greenfield"
ck "$out_vi" "$out_nc" "--vi and --next-card are identical aliases"
has "$out_vi" "tóm tắt:" "emits Vietnamese summary line"
has "$out_vi" "quyết định cần chốt (tối đa 1):" "emits single-decision line"
ck 1 "$(count_lines "$out_vi" '^--- THẺ BƯỚC TIẾP THEO')" "renders exactly one Next-Step Card header"
ck 1 "$(count_lines "$out_vi" '^Web đã đổi:')" "renders exactly one Web đã đổi field"
ck 1 "$(count_lines "$out_vi" '^Việc tiếp theo:')" "renders exactly one Việc tiếp theo field"
ck 1 "$(count_lines "$out_vi" '^Ai làm:')" "renders exactly one Ai làm field"
ck 1 "$(count_lines "$out_vi" '^Vì sao:')" "renders exactly one Vì sao field"
ck 1 "$(count_lines "$out_vi" '^Bằng chứng còn thiếu:')" "renders exactly one Bằng chứng còn thiếu field"
has "$out_vi" "Web đã đổi: Chưa có tệp web/mã nguồn nào thay đổi" "greenfield Web đã đổi reports clean new project dir"
has "$out_vi" "Ai làm: Bạn chốt 1 quyết định mở" "greenfield Ai làm assigns open decision + handoff clearly"
has "$out_vi" "test xanh không thay được bằng chứng chạy thật" "reminds green tests do not replace real world-state proof"
has "$out_vi" "PIN v1" "preserves PIN v1 safety footer"
test ! -e "$SB/flow" && test ! -e "$SB/cards"
ck 0 "$?" "status --vi on empty directory creates no flow/ or cards/ directory"

echo "B) Brownfield existing web repo detection (OpenSpec delta entry)"
newsb
mkdir -p "$SB/src"
printf '{"name":"tiem-banh-mi","version":"1.0.0"}\n' > "$SB/package.json"
printf '<!doctype html><html><head><title>Tiệm Bánh Mì Sài Gòn</title></head><body></body></html>\n' > "$SB/index.html"
printf 'console.log("menu");\n' > "$SB/src/menu.js"
out_bf="$(bash "$RUN" status --vi 2>&1)"; rc_bf=$?
ck 0 "$rc_bf" "status --vi on existing web repo exits 0"
has "$out_bf" "ĐÃ CÓ SẴN MÃ NGUỒN" "detects existing brownfield codebase"
has "$out_bf" "package.json" "lists package.json marker"
has "$out_bf" "tiem-banh-mi" "surfaces package name context"
has "$out_bf" "flow.sh assess" "recommends brownfield assess first instead of blind stage-00"

echo "C) Mid-planning blocked stage with ## Open decisions surfaces at most 1 decision"
newsb
clean_stage 00-idea
clean_stage 01-research
cat > "$SB/flow/02-scope.md" <<'EOF'
# 02-scope
## Gate
- [x] scope table honest
## Features in v1
- Đặt lịch cắt tóc | Impact: H | Grade: A
## Open decisions
- [ ] Khách đặt lịch cần đặt cọc qua VietQR hay chỉ xác nhận số điện thoại?
- [ ] Có gửi SMS nhắc lịch ở bản v1 không?
EOF
out_od="$(bash "$RUN" resume --vi 2>&1)"; rc_od=$?
ck 0 "$rc_od" "resume --vi on blocked 02-scope exits 0"
has "$out_od" "quyết định cần chốt (tối đa 1): 02-scope.md: Khách đặt lịch cần đặt cọc qua VietQR" "surfaces the top unresolved open decision"
no "$out_od" "quyết định cần chốt.*gửi SMS nhắc lịch" "does not dump the second open decision into the single-question slot"
has "$out_od" "flow/02-scope.md" "points to flow/02-scope.md in card"

echo "D) Cold-session card takeover + green-tests-only false-done trap on web project"
newsb
for s in 00-idea 01-research 02-scope 03-prd 04-adr 05-contract; do clean_stage "$s"; done
mkdir -p "$SB/cards"
printf 'web\n' > "$SB/PROJECT_TYPE"
printf 'work\n' > "$SB/MODE"
cat > "$SB/cards/C-001.md" <<'EOF'
# C-001 — Form đặt bàn quán phở
status: todo
deps: none
## Scope
 Hiển thị form đặt bàn với API_KEY=super_secret_token_123456.
## Allowed files
src/booking.js, index.html
## Verify
- [x] npm test
## Done-evidence
Live deployed URL + curl 200
## Evidence
$ npm test
PASS 6/6 unit tests green (exit 0)
EOF
out_trap="$(bash "$RUN" resume --vi 2>&1)"; rc_trap=$?
ck 0 "$rc_trap" "resume --vi on green-tests-only web card exits 0"
ck 1 "$(count_lines "$out_trap" '^Web đã đổi:')" "card takeover renders exactly one Web đã đổi field"
ck 1 "$(count_lines "$out_trap" '^Ai làm:')" "card takeover renders exactly one Ai làm field"
has "$out_trap" "Ai làm: Bạn xác nhận thực hiện; ngay sau đó AI làm đúng bước tiếp theo" "ready card with 0 open questions clarifies user-confirm -> AI-execute handoff"
has "$out_trap" "CHƯA KIỂM" "green-tests-only card is explicitly classified as CHƯA KIỂM"
no "$out_trap" "KIỂM TRA THẤT BẠI" "CHƯA KIỂM card is never conflated with KIỂM TRA THẤT BẠI"
no "$out_trap" "BẰNG CHỨNG BẢN CŨ" "CHƯA KIỂM card is never conflated with BẰNG CHỨNG BẢN CŨ"
has "$out_trap" "CHƯA ĐƯỢC chốt 'done' cho C-001" "explicitly warns against marking C-001 done on green tests alone"
has "$out_trap" "test xanh không thay được bằng chứng chạy thật" "states green tests cannot replace real execution evidence"
has "$out_trap" "false-done" "warns about false-done"
no "$out_trap" "super_secret_token_123456" "redacts secret in scope"
has "$out_trap" '\[REDACTED:credential\]' "places redaction marker"

out_card_vi="$(bash "$RUN" resume --card C-001 --vi 2>&1)"; rc_cvi=$?
out_vi_card="$(bash "$RUN" resume --vi --card=C-001 2>&1)"; rc_vic=$?
ck 0 "$rc_cvi" "resume --card C-001 --vi exits 0"
ck 0 "$rc_vic" "resume --vi --card=C-001 exits 0"
ck "$out_card_vi" "$out_vi_card" "--card and --vi flag order independent"

echo "E) Receipt v1: out-of-scope commit preserves current semantic_gate vs in-scope commit marks stale"
clean
SB="$(mktemp -d)"
export FLOW_PROJECT_ROOT="$SB"
ORIG_HOME="${HOME:-}"
export HOME="$SB/home"
mkdir -p "$SB/home" "$SB/flow" "$SB/cards" "$SB/bin" "$SB/src" "$SB/docs"
test_cfg="$SB/home/test.gitconfig"
if command -v cygpath >/dev/null 2>&1; then test_cfg="$(cygpath -m "$test_cfg")"; fi
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$test_cfg"
for s in 00-idea 01-research 02-scope 03-prd 04-adr 05-contract; do clean_stage "$s"; done
printf 'web\n' > "$SB/PROJECT_TYPE"
cat > "$SB/bin/semantic_owner.sh" <<'EOS'
#!/usr/bin/env bash
set -u
fp=""
while [ $# -gt 0 ]; do case "$1" in --subject-fingerprint) shift; fp="${1:-}";; esac; shift 2>/dev/null || true; done
printf 'schema: flow-semantic-result/v1\nsubject_fingerprint: %s\nverdict: pass\ncritical_count: 0\nhigh_count: 0\nevidence_ref: none\n' "$fp"
EOS
cat > "$SB/bin/live_probe.sh" <<'EOS'
#!/usr/bin/env bash
exit 0
EOS
cat > "$SB/bin/live_oracle.sh" <<'EOS'
#!/usr/bin/env bash
set -u
rev=""
while [ $# -gt 0 ]; do case "$1" in --subject-revision) shift; rev="${1:-}";; esac; shift 2>/dev/null || true; done
printf '%s\n' "$rev"
EOS
chmod +x "$SB/bin/semantic_owner.sh" "$SB/bin/live_probe.sh" "$SB/bin/live_oracle.sh"
cat > "$SB/bin/owner_stage_05.txt" <<'EOF'
schema: flow-attestation-owner/v1
kind: semantic_gate
subject_id: 05-contract
target_id: none
command: repo:bin/semantic_owner.sh
revision_oracle: none
EOF
cat > "$SB/bin/owner_card_sem.txt" <<'EOF'
schema: flow-attestation-owner/v1
kind: semantic_gate
subject_id: C-001
target_id: none
command: repo:bin/semantic_owner.sh
revision_oracle: none
EOF
cat > "$SB/bin/owner_card_live.txt" <<'EOF'
schema: flow-attestation-owner/v1
kind: live_verify
subject_id: C-001
target_id: prod-web
command: repo:bin/live_probe.sh
revision_oracle: repo:bin/live_oracle.sh
EOF
printf 'v0\n' > "$SB/src/app.js"
printf 'notes v0\n' > "$SB/docs/notes.md"
cat > "$SB/cards/C-001.md" <<'EOF'
# C-001 — Trang đặt món
status: done
deps: none
implements: none
risk: standard
risk-reason: web feature
risk-ack: none
## Scope
Trang đặt món online.
## Allowed files
src/app.js
## Verify
- [x] curl -fsS https://pho-ngon.vn/healthz
## Done-evidence
Live URL + curl 200
## Evidence
Live URL: https://pho-ngon.vn/healthz
$ curl -fsS https://pho-ngon.vn/healthz -> 200 OK (exit 0)
EOF
git -C "$SB" init -q
git -C "$SB" config user.email "test@example.com"
git -C "$SB" config user.name "Tester"
printf '/.flow/\n/PROJECT_TYPE\n' > "$SB/.gitignore"
git -C "$SB" add .
git -C "$SB" commit -q -m "base R0"
R0="$(git -C "$SB" rev-parse HEAD)"

printf 'v1 feature\n' > "$SB/src/app.js"
git -C "$SB" add src/app.js
git -C "$SB" commit -q -m "card C-001 impl R1"
R1="$(git -C "$SB" rev-parse HEAD)"

bash "$RUN" attest semantic --stage 05-contract --revision "$R1" --owner bin/owner_stage_05.txt >/dev/null 2>&1
ck 0 "$?" "mint stage 05 semantic receipt at R1"
bash "$RUN" attest semantic --card C-001 --base "$R0" --revision "$R1" --owner bin/owner_card_sem.txt >/dev/null 2>&1
ck 0 "$?" "mint card C-001 semantic receipt at R1"
bash "$RUN" attest live-verify C-001 --revision "$R1" --owner bin/owner_card_live.txt >/dev/null 2>&1
ck 0 "$?" "mint card C-001 live-verify receipt at R1"

# Out-of-scope commit R2 (touches ONLY docs/notes.md, outside C-001 diff)
printf 'notes v2 out of scope\n' > "$SB/docs/notes.md"
git -C "$SB" add docs/notes.md
git -C "$SB" commit -q -m "docs: unrelated note R2"
R2="$(git -C "$SB" rev-parse HEAD)"

out_oos="$(bash "$RUN" resume --vi 2>&1)"; rc_oos=$?
ck 0 "$rc_oos" "resume --vi after out-of-scope commit exits 0"
ck 1 "$(count_lines "$out_oos" '^Web đã đổi:')" "git repo renders exactly one Web đã đổi field"
ck 1 "$(count_lines "$out_oos" '^Ai làm:')" "git repo renders exactly one Ai làm field"
has "$out_oos" "Web đã đổi: Commit gần nhất .*docs: unrelated note R2.*docs/notes.md" "Web đã đổi summarizes latest Git commit and changed path"
has "$out_oos" "card_semantic=current (pass, HỢP LỆ — giữ nguyên hiệu lực qua commit mới ngoài phạm vi card, KHÔNG bị stale)" "confirms semantic receipt survived out-of-scope commit"
has "$out_oos" "KHÔNG cần ký lại semantic_gate cho C-001" "advises not re-minting surviving semantic receipt"

# Test Web đã đổi on dirty uncommitted web file (and verify no .git/index.lock left behind)
printf '<html>dirty preview</html>\n' > "$SB/index.html"
out_dirty_web="$(bash "$RUN" resume --vi 2>&1)"; rc_dirty_web=$?
ck 0 "$rc_dirty_web" "resume --vi with dirty web file exits 0"
has "$out_dirty_web" "Web đã đổi: Chưa commit (1 tệp): index.html" "Web đã đổi reflects uncommitted web file alongside latest commit"
test ! -e "$SB/.git/index.lock"
ck 0 "$?" "passive Web đã đổi leaves no .git/index.lock"
rm -f "$SB/index.html"

# Test verdict: override accuracy (reports override, never falsely claims pass/verified)
sem_rcp="$SB/.flow/attestations/semantic_gate/card-C-001.receipt"
sem_bak="$(cat "$sem_rcp")"
awk '{sub(/^verdict: pass$/, "verdict: override"); print}' "$sem_rcp" > "$sem_rcp.tmp" && mv "$sem_rcp.tmp" "$sem_rcp"
out_ovr="$(bash "$RUN" resume --vi 2>&1)"
has "$out_ovr" "card_semantic=current (override, HỢP LỆ" "distinguishes override verdict on surviving semantic receipt"
has "$out_ovr" "không phải 'verified'" "does not falsely promise handoff-evidence = verified when verdict is override"
printf '%s\n' "$sem_bak" > "$sem_rcp"

# Test semantic_gate=red (MUST report KIỂM TRA THẤT BẠI, never conflated with stale/cũ)
awk '{sub(/^verdict: pass$/, "verdict: fail"); print}' "$sem_rcp" > "$sem_rcp.tmp" && mv "$sem_rcp.tmp" "$sem_rcp"
out_semred="$(bash "$RUN" resume --vi 2>&1)"
has "$out_semred" "KIỂM TRA THẤT BẠI" "flags semantic_gate=red as KIỂM TRA THẤT BẠI"
has "$out_semred" "card_semantic=red" "surfaces card_semantic=red explicitly"
no "$out_semred" "cũ/không còn khớp code mới" "semantic_gate=red never calls failed check stale/cũ"
no "$out_semred" "BẰNG CHỨNG BẢN CŨ" "semantic_gate=red is never conflated with BẰNG CHỨNG BẢN CŨ"
printf '%s\n' "$sem_bak" > "$sem_rcp"

# Test live_verify=stale under auto=INACTIVE with semantic_gate=missing (MUST flag BẰNG CHỨNG BẢN CŨ, never claim clean completion)
rm -f "$sem_rcp"
out_livestale="$(bash "$RUN" resume --vi 2>&1)"
has "$out_livestale" "BẰNG CHỨNG BẢN CŨ" "flags live_verify=stale under auto=INACTIVE + sem=missing as BẰNG CHỨNG BẢN CŨ"
has "$out_livestale" "live_verify=stale" "explicitly reports live_verify=stale"
no "$out_livestale" "đã hoàn tất (" "never claims clean completion when live_verify=stale under auto=INACTIVE"
no "$out_livestale" "KIỂM TRA THẤT BẠI" "live_verify=stale is never conflated with KIỂM TRA THẤT BẠI"
printf '%s\n' "$sem_bak" > "$sem_rcp"

# Test live_verify=red under auto=INACTIVE (must warn KIỂM TRA THẤT BẠI, never report clean completion)
live_rcp="$SB/.flow/attestations/live_verify/card-C-001.receipt"
live_bak="$(cat "$live_rcp")"

# Test sem_oos=1 + auto=ACTIVE + live_verify=missing (MUST report CHƯA KIỂM, NEVER BẰNG CHỨNG BẢN CŨ)
bash "$RUN" auto >/dev/null 2>&1
ck 0 "$?" "enable auto=ACTIVE at R2 for sem_oos=1 live_verify regression checks"
rm -f "$live_rcp"
out_oos_miss="$(bash "$RUN" resume --vi 2>&1)"
has "$out_oos_miss" "auto: ACTIVE" "reports auto: ACTIVE for sem_oos=1 + live_verify=missing"
has "$out_oos_miss" "card_semantic=current (pass, HỢP LỆ" "keeps surviving semantic receipt current with auto=ACTIVE + live_verify=missing"
has "$out_oos_miss" "CHƯA KIỂM" "classifies missing live_verify under sem_oos=1 + auto=ACTIVE as CHƯA KIỂM"
has "$out_oos_miss" "attest live-verify C-001" "advises minting missing live-verify under auto=ACTIVE"
no "$out_oos_miss" "BẰNG CHỨNG BẢN CŨ" "never conflates missing live_verify under sem_oos=1 + auto=ACTIVE with BẰNG CHỨNG BẢN CŨ"

# Test sem_oos=1 + auto=ACTIVE + live_verify=current (both current -> NO BẰNG CHỨNG BẢN CŨ, NO re-mint live-verify)
bash "$RUN" attest live-verify C-001 --revision "$R2" --owner bin/owner_card_live.txt >/dev/null 2>&1
ck 0 "$?" "mint live-verify receipt at R2 for sem_oos=1 + live_verify=current check"
out_oos_cur="$(bash "$RUN" resume --vi 2>&1)"
has "$out_oos_cur" "auto: ACTIVE" "reports auto: ACTIVE for sem_oos=1 + live_verify=current"
has "$out_oos_cur" "card_semantic=current (pass, HỢP LỆ" "keeps surviving semantic receipt current with live_verify=current"
has "$out_oos_cur" "card_live_verify=current" "reports live_verify=current at R2"
has "$out_oos_cur" "KHÔNG cần ký lại semantic_gate hay live_verify cho C-001" "confirms neither semantic_gate nor live_verify needs re-minting"
no "$out_oos_cur" "BẰNG CHỨNG BẢN CŨ" "never prints BẰNG CHỨNG BẢN CŨ when both semantic_gate and live_verify are current"
no "$out_oos_cur" "attest live-verify" "never instructs re-minting live-verify when live_verify is already current"
rm -f "$SB/.flow/auto-state"
printf '%s\n' "$live_bak" > "$live_rcp"

awk '{sub(/^verdict: pass$/, "verdict: fail"); print}' "$live_rcp" > "$live_rcp.tmp" && mv "$live_rcp.tmp" "$live_rcp"
out_red="$(bash "$RUN" resume --vi 2>&1)"
has "$out_red" "KIỂM TRA THẤT BẠI" "flags live_verify=red as KIỂM TRA THẤT BẠI"
has "$out_red" "live_verify='red'" "flags live_verify=red even when auto is INACTIVE"
no "$out_red" "đã hoàn tất (" "never claims card completed cleanly when live_verify is red"
no "$out_red" "BẰNG CHỨNG BẢN CŨ" "live_verify=red is never conflated with BẰNG CHỨNG BẢN CŨ"
printf '%s\n' "$live_bak" > "$live_rcp"

# Test STALE/INVALID .flow/auto-state still treated as enforcing
printf 'corrupted_auto_state\n' > "$SB/.flow/auto-state"
out_autoinv="$(bash "$RUN" resume --vi 2>&1)"
has "$out_autoinv" "auto: INVALID" "reports INVALID auto-state"
rm -f "$SB/.flow/auto-state"

# Now make an IN-SCOPE commit R3 with a secret-like token in commit message (tests stale + Web đã đổi redaction)
printf 'v2 in-scope modification\n' > "$SB/src/app.js"
git -C "$SB" add src/app.js
git -C "$SB" commit -q -m "feat: modify src/app.js ghp_SECRET999988887777666655554444333322221111 R3"

out_stale="$(bash "$RUN" resume --vi 2>&1)"; rc_stale=$?
ck 0 "$rc_stale" "resume --vi after in-scope commit exits 0"
has "$out_stale" "card_semantic=stale" "detects semantic receipt became stale after in-scope edit"
has "$out_stale" "BẰNG CHỨNG BẢN CŨ" "classifies semantic_gate=stale as BẰNG CHỨNG BẢN CŨ"
no "$out_stale" "KIỂM TRA THẤT BẠI" "semantic_gate=stale is never conflated with KIỂM TRA THẤT BẠI"
has "$out_stale" "KHÔNG coi C-001 đã đạt bàn giao tự động" "blocks auto-handover approval when receipt is stale"
no "$out_stale" "ghp_SECRET99998888" "Web đã đổi redacts secrets in latest Git commit message"
has "$out_stale" "Web đã đổi: .*src/app.js" "Web đã đổi surfaces modified in-scope web file from R3"

# Also verify 3-way separation when cst != done (todo card with stale or red receipt)
card_bak="$(cat "$SB/cards/C-001.md")"
awk '{sub(/^status: done$/, "status: todo"); print}' "$SB/cards/C-001.md" > "$SB/cards/C-001.md.tmp" && mv "$SB/cards/C-001.md.tmp" "$SB/cards/C-001.md"
out_todo_stale="$(bash "$RUN" resume --vi 2>&1)"
has "$out_todo_stale" "BẰNG CHỨNG BẢN CŨ" "todo card with stale receipt still reports BẰNG CHỨNG BẢN CŨ"
no "$out_todo_stale" "KIỂM TRA THẤT BẠI" "todo card with stale receipt is not conflated with KIỂM TRA THẤT BẠI"
awk '{sub(/^verdict: pass$/, "verdict: fail"); print}' "$sem_rcp" > "$sem_rcp.tmp" && mv "$sem_rcp.tmp" "$sem_rcp"
out_todo_red="$(bash "$RUN" resume --vi 2>&1)"
has "$out_todo_red" "KIỂM TRA THẤT BẠI" "todo card with red semantic receipt reports KIỂM TRA THẤT BẠI"
no "$out_todo_red" "BẰNG CHỨNG BẢN CŨ" "todo card with red semantic receipt is not conflated with BẰNG CHỨNG BẢN CŨ"
printf '%s\n' "$card_bak" > "$SB/cards/C-001.md"
printf '%s\n' "$sem_bak" > "$sem_rcp"
unset GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
[ -n "$ORIG_HOME" ] && export HOME="$ORIG_HOME"

echo "F) Read-only idempotence, foreign lock safety, incompatible flags, and kill-switch FLOW_NEXT_CARD=0"
newsb
clean_stage 00-idea
before_bytes="$(find "$SB" -type f ! -path '*/.flow/*' -exec cat {} + 2>/dev/null | wc -c)"
bash "$RUN" status --vi >/dev/null 2>&1
bash "$RUN" resume --vi >/dev/null 2>&1
after_bytes="$(find "$SB" -type f ! -path '*/.flow/*' -exec cat {} + 2>/dev/null | wc -c)"
ck "$before_bytes" "$after_bytes" "status --vi and resume --vi never mutate plan state"

# Foreign lock held -> still exits 0 (read-only) and instructs STOP without FLOW_FORCE
printf '%s|sid:other-live-session|99999|otherhost|next\n' "$(date +%s)" > "$SB/flow/.lock"
out_lock="$(FLOW_SESSION_ID=MY_CLEAN_SESSION bash "$RUN" resume --vi 2>&1)"; rc_lock=$?
ck 0 "$rc_lock" "resume --vi succeeds read-only while foreign lock is held"
has "$out_lock" "DỪNG (STOP)" "card instructs STOP when foreign session holds lock"
has "$out_lock" "Ai làm: Bạn kiểm tra/đóng phiên đang giữ khóa flow/.lock; AI dừng mọi thao tác ghi" "foreign lock Ai làm assigns user check and AI stop"
has "$out_lock" "tuyệt đối không dùng FLOW_FORCE" "forbids FLOW_FORCE on live session"
rm -f "$SB/flow/.lock"

# Weak headless ppid:* lock (non-TTY without session id) must NOT falsely trigger foreign lock STOP
printf '%s|ppid:host:12345|12345|host|auto\n' "$(date +%s)" > "$SB/flow/.lock"
out_weak_lock="$(env -u FLOW_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CODEX_SESSION_ID -u CODEX_THREAD_ID -u AGY_SESSION_ID -u ANTIGRAVITY_SESSION_ID bash "$RUN" resume --vi < /dev/null 2>&1)"; rc_weak_lock=$?
ck 0 "$rc_weak_lock" "resume --vi under headless non-TTY with weak ppid:* lock exits 0"
no "$out_weak_lock" "DỪNG (STOP)" "weak headless ppid:* lock never falsely triggers foreign-lock STOP"
rm -f "$SB/flow/.lock"

# Non-English localized tty string (e.g. LANG=vi_VN "không phải một tty") is never treated as a strong TTY owner
myhost_vi="$(uname -n 2>/dev/null || echo host)"
printf '%s|tty:không phải một tty|999999|otherhost|next\n' "$(date +%s)" > "$SB/flow/.lock"
out_loc_tty="$(FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"; rc_loc_tty=$?
ck 0 "$rc_loc_tty" "resume --vi with localized non-path tty:* lock exits 0"
no "$out_loc_tty" "DỪNG (STOP)" "localized non-path tty:* lock never falsely triggers foreign-lock STOP"
rm -f "$SB/flow/.lock"

# Portable headless non-TTY under LANG=vi_VN.UTF-8 (</dev/null guarantees !isatty(0) across Linux/macOS/Windows)
# Run in an isolated sandbox so mutating `next` never diverges shared $SB across OSes.
SB_SAVED="$SB"
SB="$(mktemp -d)"
export FLOW_PROJECT_ROOT="$SB"
clean_stage 00-idea
env -u FLOW_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CODEX_SESSION_ID -u CODEX_THREAD_ID -u AGY_SESSION_ID -u ANTIGRAVITY_SESSION_ID -u LC_ALL -u LC_MESSAGES -u LANGUAGE LANG=vi_VN.UTF-8 bash "$RUN" next </dev/null >/dev/null 2>&1; rc_loc_next=$?
ck 0 "$rc_loc_next" "headless non-TTY next under LANG=vi_VN.UTF-8 exits 0"
test -f "$SB/flow/.lock"; ck 0 "$?" "headless non-TTY next under LANG=vi_VN.UTF-8 creates flow/.lock"
loc_lock_line="$(cat "$SB/flow/.lock" 2>/dev/null || true)"
has "$loc_lock_line" "|ppid:" "headless non-TTY command under LANG=vi_VN records ppid:* owner, not localized tty text"
no "$loc_lock_line" "|tty:" "headless non-TTY command under LANG=vi_VN never records fake tty:* owner"
out_after_loc="$(FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"; rc_after_loc=$?
ck 0 "$rc_after_loc" "resume --vi after exited headless LANG=vi_VN command exits 0"
no "$out_after_loc" "DỪNG (STOP)" "exited headless LANG=vi_VN command does not trigger foreign-lock STOP"
rm -rf "$SB"
SB="$SB_SAVED"
export FLOW_PROJECT_ROOT="$SB"

# Same-host dead-PID strong lock (e.g. prior session or ephemeral PTY exited) does NOT block cold takeover
printf '%s|sid:PRIOR_EXITED|999999|%s|next\n' "$(date +%s)" "$myhost_vi" > "$SB/flow/.lock"
out_dead_sid="$(FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"; rc_dead_sid=$?
ck 0 "$rc_dead_sid" "same-host dead-PID strong sid:* lock exits 0"
no "$out_dead_sid" "DỪNG (STOP)" "same-host dead-PID sid:* residual lock does not falsely trigger STOP"
printf '%s|tty:/dev/pts/999|999999|%s|card\n' "$(date +%s)" "$myhost_vi" > "$SB/flow/.lock"
out_dead_tty="$(FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"; rc_dead_tty=$?
ck 0 "$rc_dead_tty" "same-host dead-PID strong tty:/* lock exits 0"
no "$out_dead_tty" "DỪNG (STOP)" "same-host dead-PID tty:/* residual lock does not falsely trigger STOP"
rm -f "$SB/flow/.lock"

# Same-host genuinely held LIVE locks (strong foreign owner + live background ppid:* job) DO trigger STOP,
# including when resume --vi itself runs headless under LC_ALL=C without session vars, and clear once PID exits
sleep 60 </dev/null >/dev/null 2>&1 &
live_bg_pid=$!
printf '%s|sid:LIVE_HOLDER|%s|%s|next\n' "$(date +%s)" "$live_bg_pid" "$myhost_vi" > "$SB/flow/.lock"
out_hl_live="$(LC_ALL=C env -u FLOW_SESSION_ID -u CLAUDE_CODE_SESSION_ID -u CODEX_SESSION_ID -u CODEX_THREAD_ID -u AGY_SESSION_ID -u ANTIGRAVITY_SESSION_ID bash "$RUN" resume --vi </dev/null 2>&1)"; rc_hl_live=$?
ck 0 "$rc_hl_live" "headless LC_ALL=C resume --vi against live strong lock exits 0"
has "$out_hl_live" "DỪNG (STOP)" "headless LC_ALL=C resume --vi still emits STOP when strong foreign lock is genuinely held"

printf '%s|ppid:%s:%s|%s|%s|attest\n' "$(date +%s)" "$myhost_vi" "$live_bg_pid" "$live_bg_pid" "$myhost_vi" > "$SB/flow/.lock"
out_bg_live="$(FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"; rc_bg_live=$?
ck 0 "$rc_bg_live" "resume --vi against live background ppid:* PID exits 0"
has "$out_bg_live" "DỪNG (STOP)" "live background ppid:* process actively holding flow/.lock triggers STOP"
kill "$live_bg_pid" 2>/dev/null || true
wait "$live_bg_pid" 2>/dev/null || true
live_bg_pid=""
out_bg_dead="$(FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"; rc_bg_dead=$?
ck 0 "$rc_bg_dead" "resume --vi after background PID exits still exits 0"
no "$out_bg_dead" "DỪNG (STOP)" "once background PID exits, identical flow/.lock file no longer triggers STOP"
rm -f "$SB/flow/.lock"

# Fresh mid-claim lock (flow/.lock.claim + flow/.lock.d present before flow/.lock is written) triggers STOP;
# stale crashed mid-claim (> FLOW_LOCK_TTL) does NOT trigger STOP
: > "$SB/flow/.lock.claim"
mkdir -p "$SB/flow/.lock.d"
out_midclaim="$(FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"; rc_midclaim=$?
ck 0 "$rc_midclaim" "resume --vi during active mid-claim exits 0"
has "$out_midclaim" "DỪNG (STOP)" "active mid-claim flow/.lock.claim/.lock.d triggers STOP"
touch -t "$(date -d '30 minutes ago' '+%Y%m%d%H%M.%S' 2>/dev/null || date -v-30M '+%Y%m%d%H%M.%S' 2>/dev/null || echo '197001010001.00')" "$SB/flow/.lock.d" 2>/dev/null || true
out_staleclaim="$(FLOW_LOCK_TTL=1 FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"; rc_staleclaim=$?
ck 0 "$rc_staleclaim" "resume --vi with stale crashed mid-claim exits 0"
no "$out_staleclaim" "DỪNG (STOP)" "stale crashed mid-claim (> TTL) does not trigger STOP"
rm -f "$SB/flow/.lock.claim"
rm -rf "$SB/flow/.lock.d"
out_postclaim="$(FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"
no "$out_postclaim" "DỪNG (STOP)" "clearing mid-claim files restores normal card"

# Transient flow/.lock* and cards/.inflight must not leak into Web đã đổi before git info/exclude runs
SB_SAVED="$SB"
SB="$(mktemp -d)"
export FLOW_PROJECT_ROOT="$SB"
clean_stage 00-idea
git -C "$SB" init -q
git -C "$SB" config user.email "test@example.com"
git -C "$SB" config user.name "Tester"
git -C "$SB" add flow/00-idea.md
git -C "$SB" commit -q -m "seed clean stage"
mkdir -p "$SB/cards"
printf '%s|ppid:host:12345|12345|host|auto\n' "$(date +%s)" > "$SB/flow/.lock"
: > "$SB/flow/.lock.claim"
printf 'C-001 12345\n' > "$SB/cards/.inflight"
out_lock_web="$(FLOW_SESSION_ID=COLD_B bash "$RUN" resume --vi 2>&1)"; rc_lock_web=$?
ck 0 "$rc_lock_web" "resume --vi on git repo with untracked lock/inflight exits 0"
has "$out_lock_web" "Web đã đổi:" "renders Web đã đổi line on git repo with untracked lock/inflight"
no "$out_lock_web" "Web đã đổi: .*flow/\.lock" "Web đã đổi excludes untracked flow/.lock*"
no "$out_lock_web" "Web đã đổi: .*cards/\.inflight" "Web đã đổi excludes untracked cards/.inflight"
rm -rf "$SB"
SB="$SB_SAVED"
export FLOW_PROJECT_ROOT="$SB"

# Incompatible flag combinations fail closed with exit 2
bash "$RUN" status --json --vi >/dev/null 2>&1; ck 2 "$?" "status --json --vi exits 2"
bash "$RUN" status --vi --json >/dev/null 2>&1; ck 2 "$?" "status --vi --json exits 2"
bash "$RUN" resume --json --vi >/dev/null 2>&1; ck 2 "$?" "resume --json --vi exits 2"
bash "$RUN" resume --budget --vi >/dev/null 2>&1; ck 2 "$?" "resume --budget --vi exits 2"
bash "$RUN" resume --card not-valid --vi >/dev/null 2>&1; ck 2 "$?" "resume --card bad --vi exits 2"
bash "$RUN" resume --card C-999 --vi >/dev/null 2>&1; ck 1 "$?" "resume --card missing --vi exits 1"

# Kill-switch FLOW_NEXT_CARD=0 cleanly falls back to standard baseline output
base_st="$(bash "$RUN" status 2>&1)"
off_st="$(FLOW_NEXT_CARD=0 bash "$RUN" status --vi 2>&1)"; rc_off_st=$?
ck 0 "$rc_off_st" "FLOW_NEXT_CARD=0 status --vi exits 0"
ck "$base_st" "$off_st" "FLOW_NEXT_CARD=0 status --vi falls back byte-identically to baseline status"

base_rs="$(bash "$RUN" resume 2>&1)"
off_rs="$(FLOW_NEXT_CARD=0 bash "$RUN" resume --vi 2>&1)"; rc_off_rs=$?
ck 0 "$rc_off_rs" "FLOW_NEXT_CARD=0 resume --vi exits 0"
ck "$base_rs" "$off_rs" "FLOW_NEXT_CARD=0 resume --vi falls back byte-identically to baseline resume"

# Deleting skills/flow/runner/next_card_vi.sh in a copy also degrades cleanly without error
copy_skill="$(mktemp -d)"
cp -R "$ROOT/skills/flow" "$copy_skill/flow"
rm -f "$copy_skill/flow/runner/next_card_vi.sh"
del_st="$(bash "$copy_skill/flow/runner/flow.sh" status --vi 2>&1)"; rc_del_st=$?
del_rs="$(bash "$copy_skill/flow/runner/flow.sh" resume --vi 2>&1)"; rc_del_rs=$?
rm -rf "$copy_skill"
ck 0 "$rc_del_st" "deleting next_card_vi.sh still exits 0 on status --vi"
ck "$base_st" "$del_st" "deleting next_card_vi.sh falls back cleanly to baseline status"
ck 0 "$rc_del_rs" "deleting next_card_vi.sh still exits 0 on resume --vi"
ck "$base_rs" "$del_rs" "deleting next_card_vi.sh falls back cleanly to baseline resume"

echo "G) Code-review hardening regressions (boundary redaction, UTF-8, traversal/symlink, spaced root, clean 00-inspect, CRLF, live=red)"
# 1. Pre-redaction truncation & valid multibyte Vietnamese UTF-8
newsb
for s in 00-idea 01-research 02-scope 03-prd 04-adr 05-contract; do clean_stage "$s"; done
mkdir -p "$SB/cards"
# Place a 40-char ghp_ secret straddling char 110..150 + dense Vietnamese multibyte vowels
pad_vi="Kiểm chứng hệ thống đặt lịch trực tuyến cho tiệm bánh mì Việt Nam ở quận Phú Nhuận rất kỹ lưỡng "
cat > "$SB/cards/C-001.md" <<EOF
# C-001 — Thẻ kiểm tra biên cắt UTF-8
status: todo
deps: none
## Scope
${pad_vi}${pad_vi}
## Allowed files
src/booking.ts\r
## Verify
- [ ] curl -H "X-Token: ${pad_vi}ghp_SECRET7890123456789012345678901234567890"
## Done-evidence
live url
## Evidence
(empty until done)
EOF
# Convert C-001.md to CRLF to test mawk/BSD awk CRLF resilience simultaneously
python3 -c 'import sys; p=sys.argv[1]; d=open(p,"rb").read().replace(b"\r\n",b"\n").replace(b"\n",b"\r\n"); open(p,"wb").write(d)' "$SB/cards/C-001.md"
out_utf="$(bash "$RUN" resume --vi 2>&1)"; rc_utf=$?
ck 0 "$rc_utf" "resume --vi on CRLF + multibyte card exits 0"
no "$out_utf" "ghp_SECRET" "credential straddling truncation boundary is fully redacted before slicing"
has "$out_utf" "files:   src/booking.ts" "CRLF card preserves Allowed files line"
utf_valid="$(python3 -c 'import sys; data=sys.stdin.buffer.read(); data.decode("utf-8"); print("VALID_UTF8")' <<< "$out_utf" 2>/dev/null || echo "BAD_UTF8")"
ck "VALID_UTF8" "$utf_valid" "truncated Vietnamese output remains 100% valid UTF-8"

# Simulate Windows native Python cp1252:strict stdio on Vietnamese chars (Đ, ọ, ỏ, ờ — bytes 0x90/0x8D/0x8F)
awk '{sub(/Thẻ kiểm tra biên cắt UTF-8/, "Đặt món phở bò tái nạm gầu gân sụn ọ ỏ ờ"); print}' "$SB/cards/C-001.md" > "$SB/cards/C-001.md.tmp" && mv "$SB/cards/C-001.md.tmp" "$SB/cards/C-001.md"
out_cp1252="$(PYTHONIOENCODING=cp1252:strict bash "$RUN" resume --vi 2>&1)"; rc_cp1252=$?
ck 0 "$rc_cp1252" "PYTHONIOENCODING=cp1252:strict exits 0 without crash"
no "$out_cp1252" "UnicodeDecodeError" "no Python UnicodeDecodeError under cp1252 stdio"
has "$out_cp1252" "Đặt món phở bò" "preserves Vietnamese Đ/ọ/ỏ/ờ title under cp1252 stdio"

# 2. Path traversal & real symlink rejection on --card ... --vi, plus incomplete-planning warning
printf 'TOP_SECRET_OUTSIDE\n' > "$SB/secret.md"
bash "$RUN" resume --card "C-0/../../secret" --vi >/dev/null 2>&1; ck 2 "$?" "path traversal --card C-0/../../secret --vi rejected with exit 2"
create_real_file_symlink "$SB/secret.md" "$SB/cards/C-009.md"
if [ ! -L "$SB/cards/C-009.md" ]; then
  echo "  BLOCKED [runner cannot create real file symlink recognized by Git Bash (-L false); refusing to turn skip into PASS]"
  fail=$((fail+1))
else
  ck 0 0 "fixture created real symlink cards/C-009.md recognized by Git Bash"
  out_sym="$(bash "$RUN" resume --card C-009 --vi 2>&1)"; rc_sym=$?
  ck 1 "$rc_sym" "symlinked card C-009.md rejected with exit 1"
  no "$out_sym" "TOP_SECRET_OUTSIDE" "symlinked card never leaks target content"
fi
rm -f "$SB/cards/C-009.md" "$SB/flow/05-contract.md"
out_unplanned="$(bash "$RUN" resume --card C-001 --vi 2>&1)"; rc_unp=$?
ck 0 "$rc_unp" "resume --card C-001 --vi when 05-contract missing exits 0"
has "$out_unplanned" "CHƯA hoàn tất sạch" "does not falsely claim planning 00..05 passed when a stage is missing"

# 2b. Symlinked / Windows-junctioned cards/ directory rejected on both --card and auto-pick resume --vi
newsb
for s in 00-idea 01-research 02-scope 03-prd 04-adr 05-contract; do clean_stage "$s"; done
mkdir -p "$SB/outside_cards"
cat > "$SB/outside_cards/C-009.md" <<'EOF'
# C-009 — TOP_SECRET_OUTSIDE
status: todo
deps: none
## Scope
TOP_SECRET_OUTSIDE payload
## Allowed files
src/secret.js
## Verify
- [ ] echo ok
## Done-evidence
live url
## Evidence
(empty until done)
EOF
create_real_dir_symlink_or_junction "$SB/outside_cards" "$SB/cards"
if [ ! -L "$SB/cards" ]; then
  echo "  BLOCKED [runner cannot create real dir symlink/junction recognized by Git Bash (-L false); refusing to turn skip into PASS]"
  fail=$((fail+1))
else
  ck 0 0 "fixture created real dir symlink/junction cards/ recognized by Git Bash"
  out_dsym_card="$(bash "$RUN" resume --card C-009 --vi 2>&1)"; rc_dsym_card=$?
  ck 1 "$rc_dsym_card" "symlinked cards/ dir rejected on resume --card C-009 --vi with exit 1"
  no "$out_dsym_card" "TOP_SECRET_OUTSIDE" "symlinked cards/ dir --card never leaks target content"
  out_dsym_auto="$(bash "$RUN" resume --vi 2>&1)"; rc_dsym_auto=$?
  ck 0 "$rc_dsym_auto" "resume --vi with symlinked cards/ dir exits 0 safely"
  no "$out_dsym_auto" "C-009" "resume --vi does not pick C-009 from symlinked cards/ dir"
  no "$out_dsym_auto" "TOP_SECRET_OUTSIDE" "resume --vi does not leak content from symlinked cards/ dir"
fi

# 3. Clean flow/00-inspect.md at idx=-1 advances to flow.sh next (no assess loop) & empty <title></title> safety
newsb
printf '{"name":"web-cu"}\n' > "$SB/package.json"
printf '<html><head><title></title></head></html>\n' > "$SB/index.html"
out_empty_title="$(bash "$RUN" status --vi 2>&1)"
no "$out_empty_title" "<title>" "empty <title></title> does not leak raw HTML tag"
mkdir -p "$SB/flow"
printf '# 00-inspect\n## Gate\n- [x] inspected\n' > "$SB/flow/00-inspect.md"
out_insp_clean="$(bash "$RUN" status --vi 2>&1)"
has "$out_insp_clean" "flow/00-inspect.md đã PASS" "recognizes clean brownfield 00-inspect.md"
has "$out_insp_clean" "flow.sh next" "directs clean 00-inspect.md to flow.sh next instead of looping on assess"

# 4. Spaced project path preserves ## Open decisions extraction
clean
SB="$(mktemp -d)/Dự án có dấu cách"
mkdir -p "$SB"
export FLOW_PROJECT_ROOT="$SB"
clean_stage 00-idea
clean_stage 01-research
cat > "$SB/flow/02-scope.md" <<'EOF'
# 02-scope
## Gate
- [x] ok
## Features in v1
- Đặt lịch | Impact: H | Grade: A
## Open decisions
- [ ] Cho phép đặt lịch không cần tạo tài khoản?
EOF
out_spaced="$(bash "$RUN" resume --vi 2>&1)"
has "$out_spaced" "02-scope.md: Cho phép đặt lịch không cần tạo tài khoản?" "spaced project root extracts ## Open decisions accurately"
rm -rf "$(dirname "$SB")"
SB=""

echo
echo "RESULT: $pass passed, $fail failed"
[ "$fail" -eq 0 ]