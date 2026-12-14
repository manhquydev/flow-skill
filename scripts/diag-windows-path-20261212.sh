#!/usr/bin/env bash
# Eval sections H, H2, H2b, H3, H4 only; no release, external calls or retries.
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
printf '%s  %s\n' a88ec771d8359921b8ea0bea47e30d9fcdf5bb3d03f45f24862850f8f66958c2 "$tmp/fixture.patch" | sha256sum -c -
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
for section in H H2 H2b H3 H4; do
  case "$section" in
    H) next=H2; expected=5;; H2) next=H2b; expected=5;;
    H2b) next=H3; expected=3;; H3) next=H4; expected=3;;
    H4) next=I; expected=3;;
  esac
  awk -v section="$section" -v next_case="$next" '
    /^# ---------- A\)/ { setup=0; nsetup++ }
    $0 ~ "^# ---------- " section "\\)" {selected=1; ns++}
    $0 ~ "^# ---------- " next_case "\\)" {selected=0; ne++}
    NR==1 {setup=1}
    setup || selected {print}
    END {if (ns!=1 || ne!=1 || nsetup!=1 || selected) exit 2}
  ' "$suite" > "$probe"
  printf '%s\n' 'exit "$((fail != 0))"' >> "$probe"
  bash -n "$probe"
  printf 'section=%s phase=start\n' "$section"
  # Emit only allowlisted markers; no payload, paths, native stderr or test values.
  set +e
  bash "$probe" 2>"$tmp/probe.err" | awk -v section="$section" -v expected="$expected" '
    /^  ok   \[/ {n++; printf "section=%s assertion=%d status=pass\n", section, n; fflush()}
    /^  FAIL \[/ {n++; bad++; printf "section=%s assertion=%d status=fail\n", section, n; fflush()}
    /^  skip \[/ {skip++; printf "section=%s status=unexpected_skip\n", section; fflush()}
    END {printf "section=%s count=%d expected=%d failures=%d skips=%d\n",section,n,expected,bad,skip; if(n!=expected || bad || skip) exit 1}
  '
  codes=("${PIPESTATUS[@]}")
  set -e
  printf 'section=%s phase=finish suite_rc=%d validator_rc=%d\n' "$section" "${codes[0]}" "${codes[1]}"
  if [ "${codes[0]}" -ne 0 ] || [ "${codes[1]}" -ne 0 ]; then bad=1; fi
done
exit "${bad:-0}"
