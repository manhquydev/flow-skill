#!/usr/bin/env bash
# One isolated hosted Windows verification; no release, external calls or retries.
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
rcall=0
for suite in test_flow_midtier_scanners test_flow_runner test_flow_eval; do
  rc=0
  bash "tests/$suite.sh" > "$tmp/$suite.log" 2>&1 || rc=$?
  printf 'suite=%s rc=%s\n' "$suite" "$rc"
  grep -E '^RESULT: [0-9]+ passed, [0-9]+ failed$' "$tmp/$suite.log" || :
  if [ "$rc" -ne 0 ]; then
    grep -E '^  FAIL \[' "$tmp/$suite.log" | sed -n 's/^[[:space:]]*FAIL \[\([^]]*\)\].*$/failed_assertion=\1/p' | head -25 || :
    rcall=1
  fi
done
if ! grep -Fq 'non-Darwin without timeout/gtimeout -> partial' "$tmp/test_flow_runner.log"; then rcall=1; else echo 'doctor_partial_asserted=1'; fi
if ! awk '
  /^H\) / {s="H"; next}
  /^H2\) / {s="H2"; next}
  /^H2b\) / {s="H2b"; next}
  /^H3\) / {s="H3"; next}
  /^H4\) / {s=""; next}
  s ~ /^(H|H3)$/ && /ok.*genuinely ran the fixture/ {p[s]=1}
  s=="H2" && /ok.*prints REFUSED/ {p[s]=1}
  s=="H2b" && /ok.*SKIP exit 0/ {p[s]=1}
  s!="" && /^  skip / {sk[s]=1}
  END {n=split("H H2 H2b H3",a," "); for(i=1;i<=n;i++){k=a[i];printf "section=%s asserted=%d skipped=%d\n",k,p[k]+0,sk[k]+0;if(!p[k]||sk[k])bad=1};exit bad}
' "$tmp/test_flow_eval.log"; then rcall=1; fi
exit "$rcall"
