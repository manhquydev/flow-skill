#!/usr/bin/env bash
# Scanner section M only; no release, external calls or retries.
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
LS0tIGEvdGVzdHMvZml4dHVyZV9wYXRoX2xpYi5zaAorKysgYi90ZXN0cy9maXh0dXJlX3BhdGhf
bGliLnNoCkBAIC02LDYgKzYsMjUgQEAKICAgY2htb2QgK3ggIiQxLyQyIgogfQogCisjIEdpdCBC
YXNoIHRvb2xzIGNhbiBkZXBlbmQgb24gZmlsZXMgbmV4dCB0byB0aGUgb3JpZ2luYWwgZXhlY3V0
YWJsZS4KKyMgRXhwb3NlIG9ubHkgbmFtZWQgY29tbWFuZHMgd2hpbGUgdGhlIGZpeHR1cmUgUEFU
SCByZW1haW5zIGlzb2xhdGVkLgorZml4dHVyZV9mb3J3YXJkX3dpbmRvd3NfY29yZSgpIHsgIyBk
ZXN0aW5hdGlvbgorICBjYXNlICIkKHVuYW1lIC1zKSIgaW4gTUlOR1cqfE1TWVMqKSA7OyAqKSBy
ZXR1cm4gMCA7OyBlc2FjCisgIGxvY2FsIGRlc3Q9IiQxIiBuYW1lIG9yaWdpbmFsIGQKKyAgZm9y
IG5hbWUgaW4gYmFzaCBzaCBkaXJuYW1lIGVudjsgZG8KKyAgICBvcmlnaW5hbD0iIgorICAgIGZv
ciBkIGluIC91c3IvYmluIC9iaW47IGRvCisgICAgICBpZiBbIC14ICIkZC8kbmFtZS5leGUiIF07
IHRoZW4gb3JpZ2luYWw9IiRkLyRuYW1lLmV4ZSI7IGJyZWFrOyBmaQorICAgICAgaWYgWyAteCAi
JGQvJG5hbWUiIF07IHRoZW4gb3JpZ2luYWw9IiRkLyRuYW1lIjsgYnJlYWs7IGZpCisgICAgZG9u
ZQorICAgIFsgLW4gIiRvcmlnaW5hbCIgXSB8fCByZXR1cm4gMQorICAgICMgUmVtb3ZlIHRoZSBv
bGQgbmFtZXMgYmVmb3JlIHdyaXRpbmcgc28gc2hlbGwgcmVzb2x1dGlvbiBjYW5ub3QgZmFsbCBi
YWNrCisgICAgIyB0byB0aGUgY29waWVkIGV4ZWN1dGFibGUgYW5kIGEgZml4dHVyZSBzeW1saW5r
IGNhbm5vdCBhbHRlciB0aGUgaG9zdC4KKyAgICBybSAtZiAiJGRlc3QvJG5hbWUiICIkZGVzdC8k
bmFtZS5leGUiIHx8IHJldHVybiAxCisgICAgZml4dHVyZV9mb3J3YXJkX3Rvb2wgIiRkZXN0IiAi
JG5hbWUiICIkb3JpZ2luYWwiIHx8IHJldHVybiAxCisgIGRvbmUKK30KKwogZml4dHVyZV9hZGRf
cHl0aG9uKCkgeyAjIGRlc3RpbmF0aW9uLCBjb21tYW5kIG5hbWUsIG9wdGlvbmFsIG9yaWdpbmFs
IGV4ZWN1dGFibGUKICAgbG9jYWwgZGVzdD0iJDEiIG5hbWU9IiQyIiByZXNvbHZlZCBuYXRpdmUg
cnVudGltZT0iJDEvLnB5dGhvbi1ydW50aW1lIgogICByZXNvbHZlZD0iJHszOi0kKHR5cGUgLVAg
IiRuYW1lIiAyPi9kZXYvbnVsbCl9IgotLS0gYS90ZXN0cy90ZXN0X2Zsb3dfbWlkdGllcl9zY2Fu
bmVycy5zaAorKysgYi90ZXN0cy90ZXN0X2Zsb3dfbWlkdGllcl9zY2FubmVycy5zaApAQCAtNTAs
NiArNTAsNyBAQAogICAgICAgWyAtZSAiJGZha2ViaW4vJGIiIF0gfHwgbG4gLXMgIiRmIiAiJGZh
a2ViaW4vJGIiIDI+L2Rldi9udWxsIHx8IGNwICIkZiIgIiRmYWtlYmluLyRiIiAyPi9kZXYvbnVs
bAogICAgIGRvbmUKICAgZG9uZQorICBmaXh0dXJlX2ZvcndhcmRfd2luZG93c19jb3JlICIkZmFr
ZWJpbiIgfHwgcmV0dXJuIDEKICAgZml4dHVyZV9hZGRfcHl0aG9uICIkZmFrZWJpbiIgcHl0aG9u
MyB8fCByZXR1cm4gMQogICBmaXh0dXJlX2FkZF9weXRob24gIiRmYWtlYmluIiBweXRob24gfHwg
cmV0dXJuIDEKICAgcHJpbnRmICclcycgIiRmYWtlYmluIgotLS0gYS90ZXN0cy90ZXN0X2Zsb3df
cnVubmVyLnNoCisrKyBiL3Rlc3RzL3Rlc3RfZmxvd19ydW5uZXIuc2gKQEAgLTYsNiArNiw3IEBA
CiBzZXQgLXUKIEhFUkU9IiQoY2QgIiQoZGlybmFtZSAiJDAiKSIgJiYgcHdkKSIKIFJVTj0iJEhF
UkUvLi4vc2tpbGxzL2Zsb3cvcnVubmVyL2Zsb3cuc2giCisuICIkSEVSRS9maXh0dXJlX3BhdGhf
bGliLnNoIgogcGFzcz0wOyBmYWlsPTAKIGNrKCkgeyBpZiBbICIkMSIgPSAiJDIiIF07IHRoZW4g
ZWNobyAiICBvayAgIFskM10iOyBwYXNzPSQoKHBhc3MrMSkpOyBlbHNlIGVjaG8gIiAgRkFJTCBb
JDNdIGV4cGVjdGVkICQxIGdvdCAkMiI7IGZhaWw9JCgoZmFpbCsxKSk7IGZpOyB9CiBoYXMoKSB7
IGlmIHByaW50ZiAnJXMnICIkMSIgfCBncmVwIC1xIC1lICIkMiI7IHRoZW4gZWNobyAiICBvayAg
IFskM10iOyBwYXNzPSQoKHBhc3MrMSkpOyBlbHNlIGVjaG8gIiAgRkFJTCBbJDNdIjsgZmFpbD0k
KChmYWlsKzEpKTsgZmk7IH0KQEAgLTE2MSw2ICsxNjIsNyBAQAogICAgIFsgLWUgIiRub3RpbWVv
dXRiaW4vJGIiIF0gfHwgbG4gLXMgIiRmIiAiJG5vdGltZW91dGJpbi8kYiIgMj4vZGV2L251bGwg
fHwgY3AgIiRmIiAiJG5vdGltZW91dGJpbi8kYiIgMj4vZGV2L251bGwKICAgZG9uZQogZG9uZQor
Zml4dHVyZV9mb3J3YXJkX3dpbmRvd3NfY29yZSAiJG5vdGltZW91dGJpbiIgfHwgZXhpdCAxCiBp
ZiBQQVRIPSIkbm90aW1lb3V0YmluIiBjb21tYW5kIC12IHRpbWVvdXQgPi9kZXYvbnVsbCAyPiYx
IHx8IFBBVEg9IiRub3RpbWVvdXRiaW4iIGNvbW1hbmQgLXYgZ3RpbWVvdXQgPi9kZXYvbnVsbCAy
PiYxOyB0aGVuCiAgIGVjaG8gIiAgc2tpcCBbdGltZW91dC1zdGlsbC1yZXNvbHZlc10gKGNhbm5v
dCBoaWRlIHRpbWVvdXQvZ3RpbWVvdXQgb24gdGhpcyBwbGF0Zm9ybSkiCiBlbHNlCi0tLSBhL3Rl
c3RzL3Rlc3RfZmxvd19ldmFsLnNoCisrKyBiL3Rlc3RzL3Rlc3RfZmxvd19ldmFsLnNoCkBAIC00
Niw2ICs0Niw3IEBACiAgICAgICBbIC1lICIkZGVzdC8kYiIgXSB8fCBsbiAtcyAiJGYiICIkZGVz
dC8kYiIgMj4vZGV2L251bGwgfHwgY3AgIiRmIiAiJGRlc3QvJGIiIDI+L2Rldi9udWxsCiAgICAg
ZG9uZQogICBkb25lCisgIGZpeHR1cmVfZm9yd2FyZF93aW5kb3dzX2NvcmUgIiRkZXN0IiB8fCBy
ZXR1cm4gMQogICBmaXh0dXJlX2FkZF9weXRob24gIiRkZXN0IiBweXRob24zIHx8IHJldHVybiAx
CiAgIGZpeHR1cmVfYWRkX3B5dGhvbiAiJGRlc3QiIHB5dGhvbiB8fCByZXR1cm4gMQogICBwcmlu
dGYgJyVzJyAiJGRlc3QiCg==
PATCH_PAYLOAD
printf '%s  %s\n' 9f47bedd6acaea58cbd60acca9fabb6c4bbabf0e034813a8d470e9e5d3f89d35 "$tmp/fixture.patch" | sha256sum -c -
cd "$repo"
git apply --check --whitespace=error-all "$tmp/fixture.patch"
git apply --whitespace=error-all "$tmp/fixture.patch"
expected="$(printf '%s\n' tests/fixture_path_lib.sh tests/test_flow_eval.sh tests/test_flow_midtier_scanners.sh tests/test_flow_runner.sh)"
test "$(git diff --name-only)" = "$expected"
git diff --check
mkdir "$tmp/home"
export HOME="$tmp/home" LC_ALL=C
# Extract the exact suite's setup functions, stopping before its first test.
probe_path="$repo/tests/.dot-scanner-m-diagnostic.sh"
test ! -e "$probe_path"
trap 'rm -f -- "$probe_path"; rm -rf -- "$tmp"' EXIT
awk '/^echo "A\)/ { found=1; exit } {print} END {if (!found) exit 2}' \
  "$repo/tests/test_flow_midtier_scanners.sh" > "$probe_path"
cat >> "$probe_path" <<'PROBE'
fakebin=''
SB=''
trap 'if [ -n "$SB" ]; then clean; fi; if [ -n "$fakebin" ]; then rm -rf -- "$fakebin"; fi' EXIT
fakebin="$(hide_claude_bin)" 2>"$DOT_DIAG_TMP/build.err"
rc=$?
printf 'fixture_rc=%d\n' "$rc"
if [ "$rc" -ne 0 ] || [ -z "$fakebin" ] || [ ! -d "$fakebin" ]; then
  printf 'class=fixture_setup\n'; exit 1
fi
if PATH="$fakebin" command -v claude >/dev/null 2>&1; then
  printf 'class=unexpected_claude\n'; exit 1
fi
printf 'claude_absent=1\n'
for verb in bash sh dirname sed awk grep head tr; do
  out=''
  rc=0
  case "$verb" in
    bash|sh) out="$(PATH="$fakebin" command "$verb" -c 'printf probe_ok' 2>/dev/null)" || rc=$? ;;
    dirname) out="$(PATH="$fakebin" dirname probe_ok/file 2>/dev/null)" || rc=$? ;;
    sed) out="$(printf 'probe_ok\n' | PATH="$fakebin" sed -n '1p' 2>/dev/null)" || rc=$? ;;
    awk) out="$(printf 'probe_ok\n' | PATH="$fakebin" awk 'NR==1 {print}' 2>/dev/null)" || rc=$? ;;
    grep) out="$(printf 'probe_ok\n' | PATH="$fakebin" grep -x probe_ok 2>/dev/null)" || rc=$? ;;
    head) out="$(printf 'probe_ok\n' | PATH="$fakebin" head -n 1 2>/dev/null)" || rc=$? ;;
    tr) out="$(printf 'probe_ok\n' | PATH="$fakebin" tr -d '\r' 2>/dev/null)" || rc=$? ;;
  esac
  marker=0; [ "$out" != probe_ok ] || marker=1
  printf 'tool=%s rc=%d marker=%d\n' "$verb" "$rc" "$marker"
done
newsb
bad=0
for target in eval routing converge; do
  rc=0
  case "$target" in
    eval) out="$(PATH="$fakebin" bash "$RUN" eval 2>&1)" || rc=$? ;;
    *) out="$(PATH="$fakebin" bash "$RUN" eval --stage "$target" 2>&1)" || rc=$? ;;
  esac
  case "$out" in
    *'semantic layer unmeasured on this host'*) verdict=expected_skip ;;
    *'command not found'*|*'No such file or directory'*) verdict=tool_or_path ;;
    *'manifest not found'*|*'FLOW_EVAL_ISOLATED_CWD is set but is not a directory'*) verdict=manifest_or_guard ;;
    *) verdict=other ;;
  esac
  printf 'target=%s rc=%d class=%s\n' "$target" "$rc" "$verdict"
  if [ "$rc" -ne 0 ] || [ "$verdict" != expected_skip ]; then bad=1; fi
done
exit "$bad"
PROBE
bash -n "$probe_path"
DOT_DIAG_TMP="$tmp" bash "$probe_path"
