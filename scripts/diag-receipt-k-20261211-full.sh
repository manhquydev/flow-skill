#!/usr/bin/env bash
set -eu
tmp="$(mktemp tests/.diag-receipt-k.XXXXXXXX)"
trap 'rm -f "$tmp"' EXIT
python3 - "$tmp" <<'PYFIXTURE'
import pathlib, sys
fixture = pathlib.Path("tests/test_flow_verify_receipt.sh").read_text()
replacement = """
ev="$(grep 'verify-receipt' "$SB/.flow/events.jsonl" 2>/dev/null | tail -1)"
diag_rc="$(printf '%s\\n' "$out" | sed -nE 's/^FAIL: verify-command exited ([0-9]+)$/\\1/p' | tail -1)"
stored_rc="$(printf '%s\\n' "$ev" | sed -nE 's/.*"exit_code":([0-9]+).*/\\1/p')"
kind=other
if [ -n "$diag_rc" ]; then kind=exit; elif printf '%s' "$out" | grep -q 'sha256 calculation failed'; then kind=hash; elif printf '%s' "$out" | grep -q 'could not start sh executable'; then kind=start; elif printf '%s' "$out" | grep -q 'Traceback (most recent call last)'; then kind=traceback; fi
printf 'observation: gate=%s status=%s diagnostic=%s receipt=%s\\n' "$rc" "$kind" "${diag_rc:-absent}" "${stored_rc:-absent}"
"""
for marker in ('ck 1 "$rc" "timed-out command fails"', 'ck 1 "$rc" "TERM-trapping timeout fails"'):
    assert fixture.count(marker) == 1
    fixture = fixture.replace(marker, replacement + marker, 1)
pathlib.Path(sys.argv[1]).write_text(fixture)
PYFIXTURE
uname -srm
python3 -c 'import sys, subprocess; print(sys.executable, sys.version.split()[0], "kqueue_enabled=", getattr(subprocess, "_CAN_USE_KQUEUE", "unavailable"))'
printf 'image=%s version=%s\n' "${ImageOS:-local}" "${ImageVersion:-local}"
FLOW_RELEASE_TEST_GROUP=core bash "$tmp"
