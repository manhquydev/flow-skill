#!/usr/bin/env bash
# Regression suite for the card verify-command receipt feature:
# `verify-command: <cmd>` frontmatter runs the command at check/done time,
# records a sha256 receipt event, and fails the gate BEFORE any status change.
# Run: bash tests/test_flow_verify_receipt.sh  (Git Bash on Windows or any POSIX bash)
set -u
# Isolate receipt-positive fixtures from caller telemetry preferences.
unset DO_NOT_TRACK FLOW_LOG_DISABLE
HERE="$(cd "$(dirname "$0")" && pwd)"
RUN="$HERE/../skills/flow/runner/flow.sh"
HARNESS_PY="$HERE/../skills/flow/harness/flow_harness.py"
PY=""
for candidate in python3 python; do
  candidate_path="$(command -v "$candidate" 2>/dev/null || true)"
  if [ -n "$candidate_path" ] && "$candidate_path" -c 'import sys; sys.exit(0 if sys.version_info[0] >= 3 else 1)' >/dev/null 2>&1; then
    PY="$candidate_path"
    break
  fi
done
if [ -z "$PY" ] && command -v py >/dev/null 2>&1 && py -3 -c 'import sys; sys.exit(0 if sys.version_info[0] >= 3 else 1)' >/dev/null 2>&1; then
  PY='py -3'
fi
py_run() {
  if [ "$PY" = "py -3" ]; then py -3 "$@"; else "$PY" "$@"; fi
}
py_path() {
  case "$(uname -s 2>/dev/null || true)" in
    MINGW*|MSYS*|CYGWIN*)
      if command -v cygpath >/dev/null 2>&1; then cygpath -w "$1" 2>/dev/null || printf '%s' "$1"; else printf '%s' "$1"; fi
      ;;
    *) printf '%s' "$1" ;;
  esac
}
PY_HARNESS="$(py_path "$HARNESS_PY")"
pass=0
fail=0
ck()  { if [ "$1" = "$2" ]; then echo "  ok   [$3]"; pass=$((pass + 1)); else echo "  FAIL [$3] expected='$1' got='$2'"; fail=$((fail + 1)); fi; }
has() { if printf '%s' "$1" | grep -qF -- "$2"; then echo "  ok   [$3]"; pass=$((pass + 1)); else echo "  FAIL [$3] (missing: $2)"; fail=$((fail + 1)); fi; }
no() { if printf '%s' "$1" | grep -qF -- "$2"; then echo "  FAIL [$3] (unexpected: $2)"; fail=$((fail+1)); else echo "  ok   [$3]"; pass=$((pass+1)); fi; }

mkcard() { # $1 verify-command line ('' = none)
  SB="$(mktemp -d)"
  export FLOW_PROJECT_ROOT="$SB"
  export HOME="$SB/home"
  mkdir -p "$SB/home" "$SB/cards"
  git -C "$SB" init -q
  git -C "$SB" config user.email "t@example.com"
  git -C "$SB" config user.name "T"
  {
    printf '# C-001 — receipt fixture\nstatus: todo\ndeps: none\n'
    [ -n "$1" ] && printf 'verify-command: %s\n' "$1"
    printf '## Scope\none thing\n## Allowed files\nout.txt\n## Verify\n- [x] echo hello\n## Done-evidence\nurl\n## Evidence\n$ curl https://x/healthz -> {"ok":true}\n'
  } > "$SB/cards/C-001.md"
  if [ -n "$1" ]; then mkdir -p "$SB/.flow"; printf 'C-001\t%s\n' "$1" >> "$SB/.flow/verify-allowlist"; fi
}

echo "A) verify-command pass: card done OK + JSONL receipt with 64-hex sha256"
mkcard 'echo verify-out hello'
out="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 0 "$rc" "card done exits 0 with passing verify-command"
has "$out" "PASS: C-001 is valid" "done-gate passes"
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" 2>/dev/null | tail -1)"
[ -n "$ev" ] && ck 0 0 "verify-receipt event present" || ck 0 1 "verify-receipt event present"
has "$ev" '"card":"C-001"' "event carries card id"
has "$ev" '"cmd":"echo verify-out hello"' "event carries the command"
has "$ev" '"exit_code":0' "event carries exit_code 0"
sha="$(printf '%s' "$ev" | sed -nE 's/.*"sha256":"([0-9a-f]{64})".*/\1/p')"
expected_sha="$(printf 'verify-out hello\n' | sha256sum 2>/dev/null | awk '{print $1}')"
[ -n "$expected_sha" ] || expected_sha="$(printf 'verify-out hello\n' | shasum -a 256 2>/dev/null | awk '{print $1}')"
[ -n "$expected_sha" ] || expected_sha="$(printf 'verify-out hello\n' | py_run -c 'import hashlib,sys; print(hashlib.sha256(sys.stdin.buffer.read()).hexdigest())')"
ck "$expected_sha" "$sha" "sha256 matches exact output digest (including trailing newline)"
st="$(sed -n 's/^status: *//p' "$SB/cards/C-001.md" | tr -d '[:space:]')"
ck done "$st" "status flipped to done"
rm -rf "$SB"

echo "B) verify-command fail: gate fails, diagnostic + last lines, status unchanged"
mkcard 'echo boom; exit 3'
out="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 1 "$rc" "card done exits 1 on failing verify-command"
has "$out" "FAIL: verify-command exited 3" "diagnostic names the exit code"
has "$out" "boom" "merged output tail shown"
has "$out" "status unchanged" "status-unchanged notice"
st="$(sed -n 's/^status: *//p' "$SB/cards/C-001.md" | tr -d '[:space:]')"
ck todo "$st" "status stays todo (no mutation)"
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" 2>/dev/null | tail -1)"
has "$ev" '"exit_code":3' "receipt event records exit_code 3"
rm -rf "$SB"

echo "B2) verify-command exit 125 still emits a receipt"
mkcard 'exit 125'
out="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 1 "$rc" "card done exits 1 when verify-command exits 125"
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" 2>/dev/null | tail -1)"
has "$ev" '"exit_code":125' "command exit 125 is recorded in verify-receipt"
rm -rf "$SB"

echo "C) control: no verify-command frontmatter -> unchanged behavior, no receipt event"
mkcard ''
out="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 0 "$rc" "card done exits 0 without verify-command"
no_ev="$(grep -c 'verify-receipt' "$SB/.flow/events.jsonl" 2>/dev/null)"
no_ev="${no_ev:-0}"
ck 0 "$no_ev" "no verify-receipt event for a card without frontmatter"
st="$(sed -n 's/^status: *//p' "$SB/cards/C-001.md" | tr -d '[:space:]')"
ck done "$st" "status flipped to done (control)"
rm -rf "$SB"

echo "D) harness rollup: verify-receipt JSONL lands in verify_receipt table"
if [ -n "$PY" ] && py_run --version >/dev/null 2>&1; then
  mkcard 'printf receipt-rollup'
  bash "$RUN" card done C-001 >/dev/null 2>&1
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" init >/dev/null 2>&1
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" rollup >/dev/null 2>&1
  q="$(py_run -c '
import json, os, sqlite3
db = os.path.join(os.environ["FLOW_PROJECT_ROOT"], ".flow", "harness.db")
con = sqlite3.connect(db)
rows = con.execute("SELECT card, cmd, sha256, exit_code, epoch_s, cycle_id FROM verify_receipt WHERE card=\"C-001\" AND exit_code=0").fetchall()
print(len(rows))
if rows:
    r = rows[0]
    expected_rollup_sha = "e80a1dbbbe3f4db75e7edd14ac065e32632b08bb9e7ef8b09515b7cc2fbc7664" # sha256 of "receipt-rollup"
    ok = (r[2] == expected_rollup_sha) and ("receipt-rollup" in r[1])
    print("SHA-OK" if ok else "SHA-BAD: " + r[2])
    with open(os.path.join(os.environ["FLOW_PROJECT_ROOT"], ".flow", "events.jsonl"), encoding="utf-8") as fh:
        ev = next(o for o in map(json.loads, fh) if o.get("kind") == "verify-receipt")
    print("META-OK" if r[4:] == (ev["epoch_s"], ev["cycle_id"]) and r[4] > 0 and r[5] else "META-BAD")
else:
    print("SHA-NA")
' 2>&1)"
  ck 1 "$(printf '%s' "$q" | grep -c '^1$')" "rollup inserted a verify_receipt row"
  has "$q" "SHA-OK" "rolled-up sha256/cmd fields sane"
  has "$q" "META-OK" "fresh rollup preserves epoch and cycle from real receipt"
  rm -rf "$SB"
else
  echo "  SKIP [python unavailable: rollup assertion skipped]"
fi
echo "D2) v15 receipt upgrade: additive, nullable and safe to replay"
if [ -n "$PY" ] && py_run --version >/dev/null 2>&1; then
  SB="$(mktemp -d)"
  py_run - "$PY_HARNESS" "$(py_path "$SB")" <<'PYMETA'
import json
import os
import sqlite3
import subprocess
import sys

harness, root = sys.argv[1:]
sys.path.insert(0, os.path.dirname(harness))
import _db

db = os.path.join(root, "v15.db")
sink = os.path.join(root, "events.jsonl")
receipt = dict(kind="verify-receipt", card="C-001", cmd="printf fixture", sha256="a"*64, exit_code=0)
legacy = dict(receipt, epoch_s=100, cycle_id="cycle-old")
modern = dict(receipt, epoch_s=123, cycle_id="cycle-new")
malformed = dict(receipt, epoch_s=2**63, cycle_id={"unexpected": True})
with open(sink, "w", encoding="utf-8") as fh:
    for event in (legacy, dict(command="next", epoch_s=120, cycle_id="cycle-new"),
                  modern, receipt, malformed, dict(receipt, epoch_s=0, cycle_id=chr(0xD800))):
        fh.write(json.dumps(event) + "\n")

# Build a real v15 DB with the original migrations and its existing rollup cursor.
with sqlite3.connect(db) as con:
    for version, path in _db._migrations():
        if version <= 15:
            with open(path, encoding="utf-8") as fh:
                _db._apply_migration(con, fh.read())
    key = os.path.normcase(os.path.realpath(sink))
    con.execute("INSERT INTO verify_receipt(src,line_no,card,cmd,sha256,exit_code) VALUES (?,?,?,?,?,?)",
                (key, 1, legacy["card"], legacy["cmd"], legacy["sha256"], legacy["exit_code"]))
    con.execute("INSERT INTO rollup_cursor(src,last_line) VALUES (?,1)", (key,))

def rollup():
    out = subprocess.check_output([sys.executable, harness, "--db", db, "rollup", "--src", sink],
                                  env=dict(os.environ, FLOW_PROJECT_ROOT=root, FLOW_HARNESS_BACKEND="python"))
    return json.loads(out)

assert rollup() == {"rolled": 5, "skipped": 0}
assert rollup() == {"rolled": 0, "skipped": 0}
with sqlite3.connect(db) as con:
    assert con.execute("SELECT max(version) FROM schema_version").fetchone() == (16,)
    assert con.execute("SELECT id,card,cmd,sha256,exit_code,epoch_s,cycle_id FROM verify_receipt "
                       "WHERE line_no=1").fetchone() == (
                           1, legacy["card"], legacy["cmd"], legacy["sha256"], 0, None, None)
    assert con.execute("SELECT line_no,epoch_s,cycle_id FROM verify_receipt ORDER BY line_no").fetchall() == [
        (1, None, None), (3, 123, "cycle-new"), (4, None, None), (5, None, None), (6, 0, None)]
    assert con.execute("SELECT u.epoch_s,r.epoch_s FROM usage_event u JOIN verify_receipt r "
                       "ON u.src=r.src AND u.cycle_id=r.cycle_id").fetchall() == [(120, 123)]
    assert con.execute("SELECT last_line FROM rollup_cursor").fetchall() == [(6,)]
    con.execute("DELETE FROM rollup_cursor")
assert rollup() == {"rolled": 0, "skipped": 0}  # UNIQUE(src,line_no), even without the cursor
with sqlite3.connect(db) as con:
    assert con.execute("SELECT epoch_s,cycle_id FROM verify_receipt WHERE line_no=1").fetchone() == (None, None)
PYMETA
  ck 0 $? "upgrade keeps v15 rows and log cursor, joins new cycles and safely replays"
  rm -rf "$SB"
else
  echo "  SKIP [python unavailable: v15 receipt upgrade assertion skipped]"
fi

echo "E) body text containing verify-command is ignored (only header frontmatter parsed)"
mkcard ''
cat << 'EOC' > "$SB/cards/C-001.md"
# C-001 — no header verify command
status: todo
deps: none
## Scope
Example in body text:
verify-command: echo hostile-body-command; exit 99
## Allowed files
out.txt
## Verify
- [x] echo hello
## Done-evidence
url
## Evidence
$ curl https://x/healthz -> {"ok":true}
EOC
out="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 0 "$rc" "card done exits 0 ignoring body verify-command"
no "$out" "hostile-body-command" "body verify-command was not executed"
st="$(sed -n 's/^status: *//p' "$SB/cards/C-001.md" | tr -d '[:space:]')"
ck done "$st" "card flipped to done"
rm -rf "$SB"

echo "F) inline secrets in verify-command are masked in verify-receipt event"
mkcard 'printf "Authorization: Bearer secret_bearer_token_12345\n"'
bash "$RUN" card done C-001 >/dev/null 2>&1
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" 2>/dev/null | tail -1)"
has "$ev" '[REDACTED' "secret command masked"
no "$ev" 'secret_bearer_token_12345' "raw secret not in JSONL event"
rm -rf "$SB"

echo "G) FLOW_LOG_DISABLE=1 suppresses verify-receipt event logging"
mkcard 'echo optout-test'
FLOW_LOG_DISABLE=1 bash "$RUN" card done C-001 >/dev/null 2>&1
no_ev="$(grep -c 'verify-receipt' "$SB/.flow/events.jsonl" 2>/dev/null || true)"
no_ev="${no_ev:-0}"
ck 0 "$no_ev" "no verify-receipt emitted when FLOW_LOG_DISABLE=1"
rm -rf "$SB"

echo "H) verify-command executes only ONCE during card done"
mkcard 'printf "x" >> counter.txt && [ "$(wc -c < counter.txt | tr -d " ")" = "1" ]'
out="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 0 "$rc" "card done exits 0 with once-only execution"
has "$out" "PASS: C-001 is valid" "done-gate passes"
cnt="$(wc -c < "$SB/counter.txt" 2>/dev/null | tr -d " ")"
ck 1 "$cnt" "verify-command executed exactly once (not twice)"
rm -rf "$SB"

echo "I) harness prune resets verify_receipt table rows for pruned sink"
if [ -n "$PY" ] && py_run --version >/dev/null 2>&1; then
  mkcard 'printf prune-test'
  bash "$RUN" card done C-001 >/dev/null 2>&1
  tmpf="$(mktemp)"; cp "$SB/.flow/events.jsonl" "$tmpf"; cat "$tmpf" >> "$SB/.flow/events.jsonl"; rm -f "$tmpf"
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" init >/dev/null 2>&1
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" rollup >/dev/null 2>&1
  q1="$(py_run -c '
import os, sqlite3
db = os.path.join(os.environ["FLOW_PROJECT_ROOT"], ".flow", "harness.db")
con = sqlite3.connect(db)
print(len(con.execute("SELECT line_no FROM verify_receipt").fetchall()))
' 2>/dev/null)"
  ck 2 "$q1" "verify_receipt has 2 rows before prune"
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" prune --keep 2 >/dev/null 2>&1
  q2="$(py_run -c '
import os, sqlite3
db = os.path.join(os.environ["FLOW_PROJECT_ROOT"], ".flow", "harness.db")
con = sqlite3.connect(db)
print(len(con.execute("SELECT line_no FROM verify_receipt").fetchall()))
' 2>/dev/null)"
  ck 0 "$q2" "verify_receipt reset to 0 rows after prune"
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" rollup >/dev/null 2>&1
  q3="$(py_run -c '
import os, sqlite3
db = os.path.join(os.environ["FLOW_PROJECT_ROOT"], ".flow", "harness.db")
con = sqlite3.connect(db)
print(len(con.execute("SELECT line_no FROM verify_receipt").fetchall()))
' 2>/dev/null)"
  ck 1 "$q3" "verify_receipt re-populated cleanly after re-rollup"
  rm -rf "$SB"
fi


echo "J) unapproved and tampered verify-command fail closed"
mkcard ''
py_run - "$(py_path "$SB/cards/C-001.md")" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read().replace('status: todo\n','status: todo\nverify-command: printf \'ran\\n\' > marker.txt\n',1)
open(p,'w').write(s)
PY
out="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 1 "$rc" "unapproved done rejected"
has "$out" "allowlist" "unapproved diagnostic names allowlist"
[ ! -e "$SB/marker.txt" ] && ck 0 0 "unapproved command not run" || ck 0 1 "unapproved command not run"
out="$(bash "$RUN" check C-001 2>&1)"; rc=$?
ck 1 "$rc" "unapproved check rejected"
has "$out" "allowlist" "unapproved check names allowlist"
st="$(sed -n 's/^status: *//p' "$SB/cards/C-001.md" | tr -d '[:space:]')"; ck todo "$st" "unapproved card stays todo"
mkdir -p "$SB/.flow"; printf 'C-001\t%s\n' "printf 'ran\\n' > marker.txt" > "$SB/.flow/verify-allowlist"
py_run - "$(py_path "$SB/cards/C-001.md")" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read().replace("printf 'ran\\n' > marker.txt", "printf 'tampered\\n' > tamper.txt"); open(p,'w').write(s)
PY
out="$(bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 1 "$rc" "tampered command rejected"
[ ! -e "$SB/tamper.txt" ] && ck 0 0 "tampered command not run" || ck 0 1 "tampered command not run"
st="$(sed -n 's/^status: *//p' "$SB/cards/C-001.md" | tr -d '[:space:]')"; ck todo "$st" "tampered card stays todo"
rm -rf "$SB"

# Keep red diagnostics machine-readable; never print command text, output or receipts.
k_timeout_detail() {
  local diag receipt present reason
  diag="$(printf '%s\n' "$2" | sed -nE 's/^FAIL: verify-command exited ([0-9]{1,3})[[:space:]]*$/\1/p' | head -1)"
  reason=unclassified
  if [ -n "$diag" ]; then
    reason=runner-exit
  elif printf '%s' "$2" | grep -qF 'verify-command: sha256 calculation failed'; then
    reason=hash-failed
  fi
  present=no
  receipt=absent
  if [ -n "$3" ]; then
    present=yes
    receipt=unavailable
    if [ -n "$PY" ]; then
      receipt="$(printf '%s' "$3" | py_run -c '
import json, sys
try:
    event = json.load(sys.stdin)
    code = event.get("exit_code") if isinstance(event, dict) else None
    print(code if type(code) is int and 0 <= code <= 255 else "invalid")
except (ValueError, UnicodeError):
    print("invalid")
' 2>/dev/null)" || receipt=invalid
    fi
  fi
  printf '  K detail: card_rc=%s diagnostic_exit=%s receipt_present=%s receipt_exit=%s class=%s\n' \
    "$1" "${diag:-absent}" "$present" "$receipt" "$reason"
}

echo "K) timeout kills command process tree"
mkcard "sh -c 'sleep 5; printf leaked > leaked.txt' & echo \$! > gpid.txt; wait"
out="$(FLOW_VERIFY_TIMEOUT=1 bash "$RUN" card done C-001 2>&1)"; rc=$?
k_before="$fail"
ck 1 "$rc" "timed-out command fails"
has "$out" "exited 124" "timeout diagnostic uses 124"
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" | tail -1)"; has "$ev" '"exit_code":124' "timeout receipt records 124"
if [ "$fail" -ne "$k_before" ]; then k_timeout_detail "$rc" "$out" "$ev"; fi
sleep 0.2
case "$(uname -s 2>/dev/null || true)" in
  MINGW*|MSYS*|CYGWIN*) ;;
  *) gpid="$(cat "$SB/gpid.txt")"; if ! kill -0 "$gpid" 2>/dev/null; then ck 0 0 "grandchild process dead"; else ck 0 1 "grandchild process dead"; kill "$gpid" 2>/dev/null || true; fi ;;
esac
sleep 4.5
[ ! -e "$SB/leaked.txt" ] && ck 0 0 "timed-out child cannot write later" || ck 0 1 "timed-out child cannot write later"
rm -rf "$SB"

# A shell that exits on TERM must not leave a TERM-ignoring grandchild alive.
echo "K2) timeout kills TERM-trapping grandchild after parent exits"
mkcard "(trap '' TERM; sleep 5; printf late > leaked_term.txt) & wait"
out="$(FLOW_VERIFY_TIMEOUT=1 bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 1 "$rc" "TERM-trapping timeout fails"
has "$out" "exited 124" "TERM-trapping timeout reports 124"
sleep 5.2
[ ! -e "$SB/leaked_term.txt" ] && ck 0 0 "TERM-trapping grandchild cannot write later" || ck 0 1 "TERM-trapping grandchild cannot write later"
rm -rf "$SB"

# Darwin/XNU killpg(2) can raise EPERM when pgrp members have transitioned to SZOMB after SIGTERM.
echo "K3) timeout preserves 124 on zombie-pgrp EPERM, live-child EPERM fallback, and multi-child rapid-exit groups"
case "$(uname -s 2>/dev/null || true)" in
  MINGW*|MSYS*|CYGWIN*) ;;
  *)
    mkcard "sh -c 'sleep 5; printf leaked > leaked_k3.txt' & echo \$! > gpid_k3.txt; wait"
    k3_site="$(mktemp -d)"
    cat > "$k3_site/sitecustomize.py" <<'PY'
import errno, os, signal
_marker = os.environ.get("FLOW_TEST_KILLPG_EPERM_MARKER")
_mode = os.environ.get("FLOW_TEST_KILLPG_EPERM_MODE", "sigkill_zombie")
if _marker and hasattr(os, "killpg") and hasattr(signal, "SIGKILL"):
    _orig_killpg = os.killpg
    def _darwin_zombie_killpg(pgid, sig):
        if _mode == "both_live" or sig == signal.SIGKILL:
            if _mode == "sigkill_zombie":
                try:
                    _orig_killpg(pgid, sig)
                except OSError:
                    pass
            try:
                with open(_marker, "a") as _mf:
                    _mf.write("%s\n" % sig)
            except OSError:
                pass
            raise PermissionError(errno.EPERM, "Operation not permitted")
        return _orig_killpg(pgid, sig)
    os.killpg = _darwin_zombie_killpg
PY
    out="$(FLOW_VERIFY_TIMEOUT=1 FLOW_TEST_KILLPG_EPERM_MARKER="$SB/eperm.fired" PYTHONPATH="$k3_site${PYTHONPATH:+:$PYTHONPATH}" bash "$RUN" card done C-001 2>&1)"; rc=$?
    [ -f "$SB/eperm.fired" ] && ck 0 0 "killpg SIGKILL EPERM injected" || ck 0 1 "killpg SIGKILL EPERM injected"
    ck 1 "$rc" "killpg EPERM timeout still fails gate"
    has "$out" "exited 124" "killpg EPERM timeout diagnostic uses 124"
    no "$out" "Traceback" "killpg EPERM produces no Python traceback"
    ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" | tail -1)"; has "$ev" '"exit_code":124' "killpg EPERM receipt records 124"
    sleep 0.2
    gpid="$(cat "$SB/gpid_k3.txt")"
    if ! kill -0 "$gpid" 2>/dev/null; then ck 0 0 "killpg EPERM grandchild process dead"; else ck 0 1 "killpg EPERM grandchild process dead"; kill "$gpid" 2>/dev/null || true; fi
    rm -rf "$SB"

    # Also exercise live-child EPERM fallback (os.killpg denied on both SIGTERM and SIGKILL -> p.terminate()/p.kill() fallback)
    mkcard "sleep 5"
    out="$(FLOW_VERIFY_TIMEOUT=1 FLOW_TEST_KILLPG_EPERM_MODE=both_live FLOW_TEST_KILLPG_EPERM_MARKER="$SB/eperm_live.fired" PYTHONPATH="$k3_site${PYTHONPATH:+:$PYTHONPATH}" bash "$RUN" card done C-001 2>&1)"; rc=$?
    rm -rf "$k3_site"
    [ -f "$SB/eperm_live.fired" ] && ck 0 0 "live-child killpg EPERM injected" || ck 0 1 "live-child killpg EPERM injected"
    ck 1 "$rc" "live-child killpg EPERM fallback fails gate"
    has "$out" "exited 124" "live-child killpg EPERM fallback reports 124"
    ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" | tail -1)"; has "$ev" '"exit_code":124' "live-child killpg EPERM receipt records 124"
    rm -rf "$SB"
    ;;
esac
mkcard "sh -c 'exit 0' & sh -c 'sleep 0.05; exit 0' & sh -c 'sleep 5' & echo \$! > gpid_multi.txt; wait"
out="$(FLOW_VERIFY_TIMEOUT=1 bash "$RUN" card done C-001 2>&1)"; rc=$?
ck 1 "$rc" "multi-child rapid-exit timeout fails"
has "$out" "exited 124" "multi-child rapid-exit diagnostic uses 124"
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" | tail -1)"; has "$ev" '"exit_code":124' "multi-child rapid-exit receipt records 124"
sleep 0.2
case "$(uname -s 2>/dev/null || true)" in
  MINGW*|MSYS*|CYGWIN*) ;;
  *) gpid_m="$(cat "$SB/gpid_multi.txt")"; if ! kill -0 "$gpid_m" 2>/dev/null; then ck 0 0 "multi-child long sleeper dead"; else ck 0 1 "multi-child long sleeper dead"; kill "$gpid_m" 2>/dev/null || true; fi ;;
esac
rm -rf "$SB"

echo "L) secrets redacted in command, diagnostics, raw digest preserved"
mkcard "DB_PASS=\"alpha beta\" sh -c 'printf \"Bearer tok12345678\\n\"'"
bash "$RUN" card done C-001 >/dev/null 2>&1
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" | tail -1)"; has "$ev" '[REDACTED' "inline env command redacted"; no "$ev" 'alpha beta' "env secret absent"; no "$ev" 'tok12345678' "bearer secret absent"
rm -rf "$SB"
raw="Authorization: Bearer leak-token-987654321
DB_PASS=\"super secret value\"
"
mkcard "printf 'Authorization: Bearer leak-token-987654321\\nDB_PASS=\"super secret value\"\\n'; exit 3"
out="$(bash "$RUN" card done C-001 2>&1)"; rc=$?; ck 1 "$rc" "secret-output failure rejected"; has "$out" '[REDACTED' "diagnostic secrets redacted"; no "$out" 'leak-token-987654321' "bearer absent from diagnostic"; no "$out" 'super secret value' "password absent from diagnostic"
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" | tail -1)"; expected_sha="$(printf '%s' "$raw" | sha256sum 2>/dev/null | awk '{print $1}')"; [ -n "$expected_sha" ] || expected_sha="$(printf '%s' "$raw" | shasum -a 256 2>/dev/null | awk '{print $1}')"; [ -n "$expected_sha" ] || expected_sha="$(printf '%s' "$raw" | py_run -c 'import hashlib,sys; print(hashlib.sha256(sys.stdin.buffer.read()).hexdigest())')"; has "$ev" "\"sha256\":\"$expected_sha\"" "receipt hashes raw unredacted bytes"
rm -rf "$SB"

echo "M) telemetry opt-outs affect logging only"
for opt in FLOW_LOG_DISABLE DO_NOT_TRACK; do
  mkcard ''
  py_run - "$(py_path "$SB/cards/C-001.md")" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read().replace('status: todo\n','status: todo\nverify-command: echo unapproved\n',1); open(p,'w').write(s)
PY
  out="$(env "$opt=1" bash "$RUN" card done C-001 2>&1)"; rc=$?; ck 1 "$rc" "$opt unapproved still fails"; [ ! -e "$SB/unapproved" ] && ck 0 0 "$opt command not run" || ck 0 1 "$opt command not run"
  mkdir -p "$SB/.flow"
  printf 'C-001\techo unapproved\nC-001\tprintf fail; exit 3\nC-001\techo ran > ran.txt\n' > "$SB/.flow/verify-allowlist"
  py_run - "$(py_path "$SB/cards/C-001.md")" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read().replace('echo unapproved','printf fail; exit 3'); open(p,'w').write(s)
PY
  out="$(env "$opt=1" bash "$RUN" card done C-001 2>&1)"; rc=$?; ck 1 "$rc" "$opt failing approved still fails"
  py_run - "$(py_path "$SB/cards/C-001.md")" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read().replace('printf fail; exit 3','echo ran > ran.txt'); open(p,'w').write(s)
PY
  out="$(env "$opt=1" bash "$RUN" card done C-001 2>&1)"; rc=$?; ck 0 "$rc" "$opt passing approved succeeds"; [ -f "$SB/ran.txt" ] && ck 0 0 "$opt passing command executes" || ck 0 1 "$opt passing command executes"; st="$(sed -n 's/^status: *//p' "$SB/cards/C-001.md" | tr -d '[:space:]')"; ck done "$st" "$opt card becomes done"; no_ev="$(grep -c verify-receipt "$SB/.flow/events.jsonl" 2>/dev/null || true)"; ck 0 "${no_ev:-0}" "$opt suppresses receipt events"; rm -rf "$SB"
done

echo "N) non-canonical harness source prune resets sink and cursor"
if [ -n "$PY" ] && py_run --version >/dev/null 2>&1; then
  mkcard 'printf noncanonical'
  bash "$RUN" card done C-001 >/dev/null 2>&1
  grep 'verify-receipt' "$SB/.flow/events.jsonl" > "$SB/.flow/receipts.tmp"
  cat "$SB/.flow/receipts.tmp" "$SB/.flow/receipts.tmp" > "$SB/.flow/events.jsonl"
  rm -f "$SB/.flow/receipts.tmp"
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" init >/dev/null 2>&1
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" rollup --src "$(py_path "$SB/.flow/../.flow/events.jsonl")" >/dev/null 2>&1
  db="$SB/.flow/harness.db"
  q="$(py_run -c 'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); print(c.execute("select count(*) from verify_receipt").fetchone()[0])' "$(py_path "$db")")"; ck 2 "$q" "non-canonical rollup inserted duplicate receipts"
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" prune --keep 1 >/dev/null 2>&1
  q="$(py_run -c 'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); print(c.execute("select count(*) from verify_receipt").fetchone()[0], c.execute("select count(*) from rollup_cursor").fetchone()[0])' "$(py_path "$db")")"; ck '0 0' "$q" "prune clears receipt and cursor rows"
  FLOW_PROJECT_ROOT="$(py_path "$SB")" py_run "$PY_HARNESS" rollup >/dev/null 2>&1
  q="$(py_run -c 'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); print(c.execute("select count(*) from verify_receipt").fetchone()[0])' "$(py_path "$db")")"; ck 1 "$q" "rollup repopulates after reset"
  # A literal underscore in the pruned source must not wildcard-delete a sibling source.
  p_a="$SB/p_a"; pXa="$SB/pXa"
  mkdir -p "$p_a/.flow" "$pXa/.flow"
  printf 'one\ntwo\n' > "$p_a/.flow/events.jsonl"
  FLOW_PROJECT_ROOT="$(py_path "$p_a")" py_run "$PY_HARNESS" init >/dev/null 2>&1
  py_run - "$(py_path "$p_a/.flow/harness.db")" "$(py_path "$p_a/.flow/events.jsonl")" "$(py_path "$pXa/.flow/events.jsonl")" <<'PYSQL'
import sqlite3,sys
c=sqlite3.connect(sys.argv[1])
for table in ('usage_event','verify_receipt','rollup_cursor'):
    if table == 'verify_receipt':
        c.execute("INSERT INTO verify_receipt(src,line_no,card,cmd,sha256,exit_code) VALUES(?,1,'C-X','x','x',0)",(sys.argv[2]+'#tag',))
        c.execute("INSERT INTO verify_receipt(src,line_no,card,cmd,sha256,exit_code) VALUES(?,1,'C-X','x','x',0)",(sys.argv[3]+'#tag',))
    elif table == 'usage_event':
        c.execute("INSERT INTO usage_event(src,line_no) VALUES(?,1)",(sys.argv[2]+'#tag',))
        c.execute("INSERT INTO usage_event(src,line_no) VALUES(?,1)",(sys.argv[3]+'#tag',))
    else:
        c.execute("INSERT INTO rollup_cursor(src,last_line) VALUES(?,1)",(sys.argv[2]+'#tag',))
        c.execute("INSERT INTO rollup_cursor(src,last_line) VALUES(?,1)",(sys.argv[3]+'#tag',))
c.commit()
PYSQL
  out="$(FLOW_PROJECT_ROOT="$(py_path "$p_a")" py_run "$PY_HARNESS" prune --keep 1 2>&1)"; rc=$?; ck 0 "$rc" "prune CLI succeeds without unsupported --src"
  db="$p_a/.flow/harness.db"
  q="$(py_run -c 'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); p=sys.argv[2]; print(*(c.execute("select count(*) from "+t+" where substr(src,1,length(?))=?",(p+"#",p+"#")).fetchone()[0] for t in ("verify_receipt","usage_event","rollup_cursor")))' "$(py_path "$db")" "$(py_path "$p_a/.flow/events.jsonl")")"; ck '0 0 0' "$q" "prune deletes p_a rows in all three tables"
  q="$(py_run -c 'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); p=sys.argv[2]; print(*(c.execute("select count(*) from "+t+" where substr(src,1,length(?))=?",(p+"#",p+"#")).fetchone()[0] for t in ("verify_receipt","usage_event","rollup_cursor")))' "$(py_path "$db")" "$(py_path "$pXa/.flow/events.jsonl")")"; ck '1 1 1' "$q" "prune preserves pXa sibling rows in all three tables"
  rm -rf "$SB"
fi

echo
echo "RESULT: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
