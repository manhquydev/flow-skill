#!/usr/bin/env bash
# Offline corrected-tail vs corrected-tail + tr; no live eval, release or retry.
set -euo pipefail
test "$#" -eq 1
repo="${1%/skills/flow/runner/flow.sh}"
test "$repo" != "$1"
test "$(git -C "$repo" rev-parse HEAD)" = f1b42aa58713e196cfae3a183de95591985126e8
test "$(git -C "$repo" rev-parse 'HEAD^{tree}')" = 00c098b54919a947726c9ce4c4aff4204fdda8b6
test -z "$(git -C "$repo" status --porcelain)"
case "$(uname -s)" in MINGW*|MSYS*) ;; *) exit 2 ;; esac
command -v node >/dev/null
if command -v claude >/dev/null; then echo "refuse_real_claude=1"; exit 2; fi
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
base64 -d > "$tmp/fixture.patch" <<'PATCH_PAYLOAD'
ZGlmZiAtLWdpdCBhL3Rlc3RzL2ZpeHR1cmVfcGF0aF9saWIuc2ggYi90ZXN0cy9maXh0dXJlX3Bh
dGhfbGliLnNoCmluZGV4IGI4MzYyNTMuLmVjN2M3NDkgMTAwNzU1Ci0tLSBhL3Rlc3RzL2ZpeHR1
cmVfcGF0aF9saWIuc2gKKysrIGIvdGVzdHMvZml4dHVyZV9wYXRoX2xpYi5zaApAQCAtNiw2ICs2
LDI2IEBAIGZpeHR1cmVfZm9yd2FyZF90b29sKCkgeyAjIGRlc3RpbmF0aW9uLCBjb21tYW5kIG5h
bWUsIG9yaWdpbmFsIGV4ZWN1dGFibGUKICAgY2htb2QgK3ggIiQxLyQyIgogfQogCisjIEdpdCBC
YXNoIHRvb2xzIGNhbiBkZXBlbmQgb24gZmlsZXMgbmV4dCB0byB0aGUgb3JpZ2luYWwgZXhlY3V0
YWJsZS4KKyMgRXhwb3NlIG9ubHkgbmFtZWQgY29tbWFuZHMgd2hpbGUgdGhlIGZpeHR1cmUgUEFU
SCByZW1haW5zIGlzb2xhdGVkLgorZml4dHVyZV9mb3J3YXJkX3dpbmRvd3NfY29yZSgpIHsgIyBk
ZXN0aW5hdGlvbiwgb3B0aW9uYWwgZml4dHVyZS1zcGVjaWZpYyB0b29scworICBjYXNlICIkKHVu
YW1lIC1zKSIgaW4gTUlOR1cqfE1TWVMqKSA7OyAqKSByZXR1cm4gMCA7OyBlc2FjCisgIGxvY2Fs
IGRlc3Q9IiQxIiBuYW1lIG9yaWdpbmFsIGQKKyAgc2hpZnQKKyAgZm9yIG5hbWUgaW4gYmFzaCBz
aCBkaXJuYW1lIGVudiAiJEAiOyBkbworICAgIG9yaWdpbmFsPSIiCisgICAgZm9yIGQgaW4gL3Vz
ci9iaW4gL2JpbjsgZG8KKyAgICAgIGlmIFsgLXggIiRkLyRuYW1lLmV4ZSIgXTsgdGhlbiBvcmln
aW5hbD0iJGQvJG5hbWUuZXhlIjsgYnJlYWs7IGZpCisgICAgICBpZiBbIC14ICIkZC8kbmFtZSIg
XTsgdGhlbiBvcmlnaW5hbD0iJGQvJG5hbWUiOyBicmVhazsgZmkKKyAgICBkb25lCisgICAgWyAt
biAiJG9yaWdpbmFsIiBdIHx8IHJldHVybiAxCisgICAgIyBSZW1vdmUgdGhlIG9sZCBuYW1lcyBi
ZWZvcmUgd3JpdGluZyBzbyBzaGVsbCByZXNvbHV0aW9uIGNhbm5vdCBmYWxsIGJhY2sKKyAgICAj
IHRvIHRoZSBjb3BpZWQgZXhlY3V0YWJsZSBhbmQgYSBmaXh0dXJlIHN5bWxpbmsgY2Fubm90IGFs
dGVyIHRoZSBob3N0LgorICAgIHJtIC1mICIkZGVzdC8kbmFtZSIgIiRkZXN0LyRuYW1lLmV4ZSIg
fHwgcmV0dXJuIDEKKyAgICBmaXh0dXJlX2ZvcndhcmRfdG9vbCAiJGRlc3QiICIkbmFtZSIgIiRv
cmlnaW5hbCIgfHwgcmV0dXJuIDEKKyAgZG9uZQorfQorCiBmaXh0dXJlX2FkZF9weXRob24oKSB7
ICMgZGVzdGluYXRpb24sIGNvbW1hbmQgbmFtZSwgb3B0aW9uYWwgb3JpZ2luYWwgZXhlY3V0YWJs
ZQogICBsb2NhbCBkZXN0PSIkMSIgbmFtZT0iJDIiIHJlc29sdmVkIG5hdGl2ZSBydW50aW1lPSIk
MS8ucHl0aG9uLXJ1bnRpbWUiCiAgIHJlc29sdmVkPSIkezM6LSQodHlwZSAtUCAiJG5hbWUiIDI+
L2Rldi9udWxsKX0iCmRpZmYgLS1naXQgYS90ZXN0cy90ZXN0X2Zsb3dfZXZhbC5zaCBiL3Rlc3Rz
L3Rlc3RfZmxvd19ldmFsLnNoCmluZGV4IGZiOWQyNWQuLmMxOTQ3YzcgMTAwNjQ0Ci0tLSBhL3Rl
c3RzL3Rlc3RfZmxvd19ldmFsLnNoCisrKyBiL3Rlc3RzL3Rlc3RfZmxvd19ldmFsLnNoCkBAIC00
Niw2ICs0Niw3IEBAIG1ha2VfZml4dHVyZWJpbigpIHsKICAgICAgIFsgLWUgIiRkZXN0LyRiIiBd
IHx8IGxuIC1zICIkZiIgIiRkZXN0LyRiIiAyPi9kZXYvbnVsbCB8fCBjcCAiJGYiICIkZGVzdC8k
YiIgMj4vZGV2L251bGwKICAgICBkb25lCiAgIGRvbmUKKyAgZml4dHVyZV9mb3J3YXJkX3dpbmRv
d3NfY29yZSAiJGRlc3QiIHx8IHJldHVybiAxCiAgIGZpeHR1cmVfYWRkX3B5dGhvbiAiJGRlc3Qi
IHB5dGhvbjMgfHwgcmV0dXJuIDEKICAgZml4dHVyZV9hZGRfcHl0aG9uICIkZGVzdCIgcHl0aG9u
IHx8IHJldHVybiAxCiAgIHByaW50ZiAnJXMnICIkZGVzdCIKZGlmZiAtLWdpdCBhL3Rlc3RzL3Rl
c3RfZmxvd19taWR0aWVyX3NjYW5uZXJzLnNoIGIvdGVzdHMvdGVzdF9mbG93X21pZHRpZXJfc2Nh
bm5lcnMuc2gKaW5kZXggOTQ2YzJhNy4uYzFmYTkyMCAxMDA3NTUKLS0tIGEvdGVzdHMvdGVzdF9m
bG93X21pZHRpZXJfc2Nhbm5lcnMuc2gKKysrIGIvdGVzdHMvdGVzdF9mbG93X21pZHRpZXJfc2Nh
bm5lcnMuc2gKQEAgLTUwLDYgKzUwLDcgQEAgaGlkZV9jbGF1ZGVfYmluKCkgewogICAgICAgWyAt
ZSAiJGZha2ViaW4vJGIiIF0gfHwgbG4gLXMgIiRmIiAiJGZha2ViaW4vJGIiIDI+L2Rldi9udWxs
IHx8IGNwICIkZiIgIiRmYWtlYmluLyRiIiAyPi9kZXYvbnVsbAogICAgIGRvbmUKICAgZG9uZQor
ICBmaXh0dXJlX2ZvcndhcmRfd2luZG93c19jb3JlICIkZmFrZWJpbiIgc2VkIGF3ayBncmVwIGhl
YWQgdHIgfHwgcmV0dXJuIDEKICAgZml4dHVyZV9hZGRfcHl0aG9uICIkZmFrZWJpbiIgcHl0aG9u
MyB8fCByZXR1cm4gMQogICBmaXh0dXJlX2FkZF9weXRob24gIiRmYWtlYmluIiBweXRob24gfHwg
cmV0dXJuIDEKICAgcHJpbnRmICclcycgIiRmYWtlYmluIgpkaWZmIC0tZ2l0IGEvdGVzdHMvdGVz
dF9mbG93X3J1bm5lci5zaCBiL3Rlc3RzL3Rlc3RfZmxvd19ydW5uZXIuc2gKaW5kZXggNDEwNjMx
Yy4uNGQ0ZDRjNCAxMDA2NDQKLS0tIGEvdGVzdHMvdGVzdF9mbG93X3J1bm5lci5zaAorKysgYi90
ZXN0cy90ZXN0X2Zsb3dfcnVubmVyLnNoCkBAIC02LDYgKzYsNyBAQAogc2V0IC11CiBIRVJFPSIk
KGNkICIkKGRpcm5hbWUgIiQwIikiICYmIHB3ZCkiCiBSVU49IiRIRVJFLy4uL3NraWxscy9mbG93
L3J1bm5lci9mbG93LnNoIgorLiAiJEhFUkUvZml4dHVyZV9wYXRoX2xpYi5zaCIKIHBhc3M9MDsg
ZmFpbD0wCiBjaygpIHsgaWYgWyAiJDEiID0gIiQyIiBdOyB0aGVuIGVjaG8gIiAgb2sgICBbJDNd
IjsgcGFzcz0kKChwYXNzKzEpKTsgZWxzZSBlY2hvICIgIEZBSUwgWyQzXSBleHBlY3RlZCAkMSBn
b3QgJDIiOyBmYWlsPSQoKGZhaWwrMSkpOyBmaTsgfQogaGFzKCkgeyBpZiBwcmludGYgJyVzJyAi
JDEiIHwgZ3JlcCAtcSAtZSAiJDIiOyB0aGVuIGVjaG8gIiAgb2sgICBbJDNdIjsgcGFzcz0kKChw
YXNzKzEpKTsgZWxzZSBlY2hvICIgIEZBSUwgWyQzXSI7IGZhaWw9JCgoZmFpbCsxKSk7IGZpOyB9
CkBAIC0xNjEsNiArMTYyLDcgQEAgZm9yIGQgaW4gL3Vzci9iaW4gL2JpbjsgZG8KICAgICBbIC1l
ICIkbm90aW1lb3V0YmluLyRiIiBdIHx8IGxuIC1zICIkZiIgIiRub3RpbWVvdXRiaW4vJGIiIDI+
L2Rldi9udWxsIHx8IGNwICIkZiIgIiRub3RpbWVvdXRiaW4vJGIiIDI+L2Rldi9udWxsCiAgIGRv
bmUKIGRvbmUKK2ZpeHR1cmVfZm9yd2FyZF93aW5kb3dzX2NvcmUgIiRub3RpbWVvdXRiaW4iIHx8
IGV4aXQgMQogaWYgUEFUSD0iJG5vdGltZW91dGJpbiIgY29tbWFuZCAtdiB0aW1lb3V0ID4vZGV2
L251bGwgMj4mMSB8fCBQQVRIPSIkbm90aW1lb3V0YmluIiBjb21tYW5kIC12IGd0aW1lb3V0ID4v
ZGV2L251bGwgMj4mMTsgdGhlbgogICBlY2hvICIgIHNraXAgW3RpbWVvdXQtc3RpbGwtcmVzb2x2
ZXNdIChjYW5ub3QgaGlkZSB0aW1lb3V0L2d0aW1lb3V0IG9uIHRoaXMgcGxhdGZvcm0pIgogZWxz
ZQo=
PATCH_PAYLOAD
printf '%s  %s\n' a88ec771d8359921b8ea0bea47e30d9fcdf5bb3d03f45f24862850f8f66958c2 "$tmp/fixture.patch" | sha256sum -c - >/dev/null 2>&1 || { echo "fixture_digest=failed"; exit 2; }
echo "fixture_digest=pass"
cd "$repo"
git apply --check --whitespace=error-all "$tmp/fixture.patch"
git apply --whitespace=error-all "$tmp/fixture.patch"
expected="$(printf '%s\n' tests/fixture_path_lib.sh tests/test_flow_eval.sh tests/test_flow_midtier_scanners.sh tests/test_flow_runner.sh)"
test "$(git diff --name-only)" = "$expected"
git diff --check
mkdir "$tmp/home"
export HOME="$tmp/home" LC_ALL=C
export TMPDIR="$tmp"
suite=tests/test_flow_eval.sh
probe=tests/.dot-eval-h-diagnostic.sh
test ! -e "$probe"
trap 'rm -f -- "$probe"; rm -rf -- "$tmp"' EXIT
# Reuse only the shipped suite's fixture setup. No live eval, retry or credentials.
awk '/^# ---------- A\)/ { exit }; { print }' "$suite" > "$probe"
cat >> "$probe" <<'EOS'
stderr_class() {
  local value
  value="$(< "$1")"
  case "$value" in
    *'requires working Python'*'sqlite3'*) printf runtime_python ;;
    *'required harness cannot start'*) printf runtime_harness_launch ;;
    *'required harness missing'*) printf runtime_harness_missing ;;
    *'graph ordering is required'*|*'FLOW_HARNESS_DISABLE is no longer supported'*) printf runtime_policy ;;
    *'attestations.sh'*'No such file'*) printf include_missing ;;
    *'error while loading shared libraries'*|*'cannot execute: required file not found'*) printf loader_error ;;
    *'command not found'*) printf missing_command ;;
    *'No such file or directory'*) printf missing_path ;;
    *'unbound variable'*) printf unbound_variable ;;
    '') printf none ;;
    *) printf other ;;
  esac
}
# Keep these controls independent: do not rely on tr to judge Python or
# cat. Preserve trailing newlines in command substitution with a sentinel.
stamp_checks() {
  local mode="$1" tool present rc marker result
  for tool in python3 python tr cat; do
    present=0; rc=0; marker=0
    command -v "$tool" >/dev/null 2>&1 && present=1
    case "$tool" in
      python3|python)
        result="$(
          "$tool" -c 'import sys, sqlite3; print("flow-python-ok" if sys.version_info >= (3, 7) else "unsupported")' 2>/dev/null
          rc=$?; printf '#'; exit "$rc"
        )" || rc=$?
        case "$result" in $'flow-python-ok\n#'|$'flow-python-ok\r\n#') marker=1 ;; esac
        ;;
      tr)
        result="$(
          printf 'flow-\rpython-\nok\r\n' | tr -d '\r\n' 2>/dev/null
          rc=$?; printf '#'; exit "$rc"
        )" || rc=$?
        test "$result" = 'flow-python-ok#' && marker=1
        ;;
      cat)
        result="$(
          printf 'flow-cat-ok\n' | cat 2>/dev/null
          rc=$?; printf '#'; exit "$rc"
        )" || rc=$?
        case "$result" in $'flow-cat-ok\n#'|$'flow-cat-ok\r\n#') marker=1 ;; esac
        ;;
    esac
    printf 'mode=%s kind=stamp tool=%s present=%s rc=%s marker=%s\n' "$mode" "$tool" "$present" "$rc" "$marker"
  done
}
report_paths() {
  local mode="$1" rc result class stderr_file diag help_rc=0 help_marker=0
  local -a checks=(bash dirname tail)
  local tool
  for tool in "${checks[@]}"; do
    rc=0
    case "$tool" in
      bash) bash -c ':' >/dev/null 2>&1 || rc=$? ;;
      dirname) dirname "$RUN" >/dev/null 2>&1 || rc=$? ;;
      tail) printf 'synthetic\n' | tail -1 >/dev/null 2>&1 || rc=$? ;;
    esac
    printf 'mode=%s kind=tool tool=%s rc=%s\n' "$mode" "$tool" "$rc"
  done
  stamp_checks "$mode"
  stderr_file="$TMPDIR/help-$mode.stderr"
  result="$(bash "$RUN" --help 2>"$stderr_file")" || help_rc=$?
  case "$result" in *'usage: bash flow.sh'*) help_marker=1 ;; esac
  diag="$(stderr_class "$stderr_file")"
  printf 'mode=%s kind=help rc=%s marker=%s stderr=%s\n' "$mode" "$help_rc" "$help_marker" "$diag"
  rc=0
  stderr_file="$TMPDIR/report-$mode.stderr"
  result="$(FLOW_EVAL_FORCE_DARWIN=1 bash "$RUN" eval --report 2>"$stderr_file")" || rc=$?
  diag="$(stderr_class "$stderr_file")"
  printf 'mode=%s kind=report_stderr class=%s\n' "$mode" "$diag"
  case "$result" in
    *'no complete batch found'*) class=report_empty ;;
    *'attestations.sh'*'No such file'*) class=include_missing ;;
    *'error while loading shared libraries'*|*'cannot execute: required file not found'*) class=loader_error ;;
    *'command not found'*) class=missing_command ;;
    *'No such file or directory'*) class=missing_path ;;
    *REFUSED*) class=unexpected_refusal ;;
    '') class=empty ;;
    *) class=other ;;
  esac
  printf 'mode=%s kind=report rc=%s class=%s\n' "$mode" "$rc" "$class"
  report_ok=0
  if test "$rc" -eq 1 && test "$class" = report_empty; then report_ok=1; fi
  test "$help_rc" -eq 0 && test "$help_marker" -eq 1 && test "$rc" -eq 1 && test "$class" = report_empty
}
newsb
unset FLOW_EVAL_UNBOUNDED
native_rc=0
report_paths native || native_rc=$?
clean
newsb
unset FLOW_EVAL_UNBOUNDED
reduced="$(make_notimeoutbin)" && [ -n "$reduced" ] && [ -d "$reduced" ] || exit 2
trap 'rm -rf -- "$reduced"; _cleanup_all' EXIT
fixture_isolated() {
  if PATH="$reduced" command -v timeout >/dev/null 2>&1 ||
     PATH="$reduced" command -v gtimeout >/dev/null 2>&1 ||
     PATH="$reduced" command -v claude >/dev/null 2>&1; then
    echo 'reduced_fixture_invariant=failed'
    exit 2
  fi
  echo 'reduced_fixture_invariant=pass'
}
fixture_isolated
reduced_rc=0
PATH="$reduced" report_paths reduced || reduced_rc=$?
clean
newsb
unset FLOW_EVAL_UNBOUNDED
native_tail="$(type -P tail)"
test -x "$native_tail"
rm -f -- "$reduced/tail"
printf '#!/usr/bin/env bash\nexec %q "$@"\n' "$native_tail" > "$reduced/tail"
chmod +x "$reduced/tail"
fixture_isolated
corrected_rc=0
PATH="$reduced" report_paths corrected || corrected_rc=$?
corrected_report_ok=$report_ok
clean
newsb
unset FLOW_EVAL_UNBOUNDED
# Hold the corrected-tail fixture fixed except for tr; leave cat alone.
native_tr="$(type -P tr)" && test -x "$native_tr" || exit 2
rm -f -- "$reduced/tr" "$reduced/tr.exe" || exit 2
fixture_forward_tool "$reduced" tr "$native_tr" || exit 2
fixture_isolated
plus_tr_rc=0
PATH="$reduced" report_paths plus_tr || plus_tr_rc=$?
printf 'comparison native=%s reduced=%s corrected=%s plus_tr=%s\n' "$native_rc" "$reduced_rc" "$corrected_rc" "$plus_tr_rc"
printf 'report_contrast corrected_ok=%s plus_tr_ok=%s\n' "$corrected_report_ok" "$report_ok"
# Preserve the stricter help + report status independently of the report contrast.
test "$native_rc" -eq 0 && test "$plus_tr_rc" -eq 0
EOS
bash -n "$probe"
# Never print raw command output, stderr, or paths.
report_rc=0
bash "$probe" >"$tmp/report.out" 2>"$tmp/report.err" || report_rc=$?
awk '/^mode=(native|reduced|corrected|plus_tr) kind=stamp tool=(python3|python|tr|cat) present=[01] rc=[0-9]+ marker=[01]$/ || /^mode=(native|reduced|corrected|plus_tr) kind=tool tool=(bash|dirname|tail) rc=[0-9]+$/ || /^mode=(native|reduced|corrected|plus_tr) kind=help rc=[0-9]+ marker=[01] stderr=(runtime_python|runtime_harness_launch|runtime_harness_missing|runtime_policy|include_missing|loader_error|missing_command|missing_path|unbound_variable|none|other)$/ || /^mode=(native|reduced|corrected|plus_tr) kind=report_stderr class=(runtime_python|runtime_harness_launch|runtime_harness_missing|runtime_policy|include_missing|loader_error|missing_command|missing_path|unbound_variable|none|other)$/ || /^mode=(native|reduced|corrected|plus_tr) kind=report rc=[0-9]+ class=(report_empty|include_missing|loader_error|missing_command|missing_path|unexpected_refusal|empty|other)$/ || /^reduced_fixture_invariant=(pass|failed)$/ || /^comparison native=[0-9]+ reduced=[0-9]+ corrected=[0-9]+ plus_tr=[0-9]+$/ || /^report_contrast corrected_ok=[01] plus_tr_ok=[01]$/ {print}' "$tmp/report.out"
printf 'probe_rc=%s\n' "$report_rc"
exit "$report_rc"
