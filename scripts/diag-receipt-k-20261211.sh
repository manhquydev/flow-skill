#!/usr/bin/env bash
set -eu
origin="$(pwd -P)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export FLOW_VERIFY_DIAG_TRACE="$tmp/trace"
mkdir -p "$tmp/site"
python3 - "$tmp" <<'PY'
import pathlib, sys
from textwrap import dedent
d = pathlib.Path(sys.argv[1])
fixture = pathlib.Path("tests/test_flow_verify_receipt.sh").read_text()
header = fixture.split('echo "A) verify-command pass:', 1)[0]
cases = 'echo "K) timeout kills command process tree"' + fixture.split('echo "K) timeout kills command process tree"', 1)[1].split('echo "L) secrets redacted', 1)[0]
replacement = """ck 1 "$rc" "timeout result rejects card"
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" 2>/dev/null | tail -1)"
diag_rc="$(printf '%s\\n' "$out" | sed -nE 's/^FAIL: verify-command exited ([0-9]+)$/\\1/p' | tail -1)"
stored_rc="$(printf '%s\\n' "$ev" | sed -nE 's/.*"exit_code":([0-9]+).*/\\1/p')"
kind=other
if [ -n "$diag_rc" ]; then kind=exit; elif printf '%s' "$out" | grep -q 'sha256 calculation failed'; then kind=hash; elif printf '%s' "$out" | grep -q 'could not start sh executable'; then kind=start; elif printf '%s' "$out" | grep -q 'Traceback (most recent call last)'; then kind=traceback; fi
printf 'observation: gate=%s status=%s diagnostic=%s receipt=%s\\n' "$rc" "$kind" "${diag_rc:-absent}" "${stored_rc:-absent}"
"""
for marker in ('ck 1 "$rc" "timed-out command fails"', 'ck 1 "$rc" "TERM-trapping timeout fails"'):
    assert cases.count(marker) == 1
    cases = cases.replace(marker, replacement, 1)
header = header.replace('RUN="$HERE/../skills/flow/runner/flow.sh"', 'RUN="$DIAG_ROOT/skills/flow/runner/flow.sh"')
(d / "narrow.sh").write_text(header + cases + '\nprintf "Narrow assertions: %s PASS, %s FAIL\\n" "$pass" "$fail"\n[ "$fail" -eq 0 ]\n')
(d / "site" / "sitecustomize.py").write_text(dedent('''
    import os
    import subprocess
    import sys
    from time import monotonic

    def install():
        logfile = os.getenv("FLOW_VERIFY_DIAG_TRACE")
        if len(sys.argv) != 6 or not logfile or not sys.argv[-1].endswith(".started"):
            return
        if "leaked.txt" not in sys.argv[3] and "leaked_term.txt" not in sys.argv[3]:
            return
        original = subprocess.Popen.wait

        def wait(process, timeout=None):
            started = monotonic()
            label = "initial" if timeout == 1 else "cleanup-timed" if timeout == 0.75 else "reap"
            try:
                result = original(process, timeout=timeout)
            except BaseException as exc:
                outcome = type(exc).__name__ + ":" + str(getattr(exc, "errno", None))
                raise
            else:
                outcome = str(result)
                return result
            finally:
                try:
                    with open(logfile, "a", encoding="utf-8") as log:
                        log.write("%s %s %.3fs\\n" % (label, outcome, monotonic() - started))
                except OSError:
                    pass

        subprocess.Popen.wait = wait

    install()
'''))
PY
export DIAG_ROOT="$origin"
unset PYTHONPATH PYTHONHOME
uname -srm
python3 -c 'import sys,subprocess; print(sys.executable, sys.version.split()[0], "kqueue_enabled=", getattr(subprocess, "_CAN_USE_KQUEUE", "unavailable"))'
if [ "$(uname -s)" = Darwin ]; then sw_vers; fi
printf 'image=%s version=%s\n' "${ImageOS:-local}" "${ImageVersion:-local}"
overall=0
for mode in plain traced traced; do
  printf '\n--- %s ---\n' "$mode"
  rc=0
  if [ "$mode" = plain ]; then
    bash "$tmp/narrow.sh" || rc=$?
  else
    : > "$FLOW_VERIFY_DIAG_TRACE"
    PYTHONPATH="$tmp/site" bash "$tmp/narrow.sh" || rc=$?
    cat "$FLOW_VERIFY_DIAG_TRACE"
  fi
  if [ "$rc" -ne 0 ]; then overall=1; fi
done
exit "$overall"
