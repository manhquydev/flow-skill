#!/usr/bin/env bash
# Manifest parity, runner failures, and exact-once deterministic shard coverage.
# Run: bash tests/test_manifest_runner.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
MANIFEST="$HERE/manifest.txt"
# Runner fixtures must not inherit the CI shard running this test suite.
unset FLOW_SUITE_SHARD FLOW_SUITE_PIN_SYNC_RELEASE FLOW_SUITE_WINDOWS_WEIGHTED
pass=0; fail=0
ck() { if [ "$1" = "$2" ]; then echo "  ok   [$3]"; pass=$((pass+1)); else echo "  FAIL [$3] expected=$1 got=$2"; fail=$((fail+1)); fi; }

# Write cleaned suite names from a manifest into $1.
clean_list() {
  : > "$1"
  [ -f "$2" ] || return 0
  while IFS= read -r suite || [ -n "$suite" ]; do
    suite="${suite%$'\r'}"
    case "$suite" in
      ''|\#*) continue ;;
    esac
    printf '%s\n' "$suite" >> "$1"
  done < "$2"
}

# Compare cleaned list vs test_*.sh in $2. Sets n_missing / n_orphan.
count_parity() {
  n_missing=0
  n_orphan=0
  local listed_file="$1"
  local disk="$2"
  local f base
  while IFS= read -r suite || [ -n "$suite" ]; do
    [ -n "$suite" ] || continue
    [ -f "$disk/$suite" ] || n_missing=$((n_missing + 1))
  done < "$listed_file"
  for f in "$disk"/test_*.sh; do
    [ -f "$f" ] || continue
    base="${f##*/}"
    grep -qxF "$base" "$listed_file" || n_orphan=$((n_orphan + 1))
  done
}

listed=$(mktemp)
clean_list "$listed" "$MANIFEST"

echo "A) live tree: every manifest entry exists on disk"
count_parity "$listed" "$HERE"
ck 0 "$n_missing" "manifest -> disk (no missing files)"

echo "B) live tree: every tests/test_*.sh is listed in the manifest"
ck 0 "$n_orphan" "disk -> manifest (no orphans)"

echo "C) synthetic: orphan on disk is detected"
tmp=$(mktemp -d)
mkdir -p "$tmp/tests"
printf 'test_a.sh\n' > "$tmp/tests/manifest.txt"
: > "$tmp/tests/test_a.sh"
: > "$tmp/tests/test_orphan.sh"
syn=$(mktemp)
clean_list "$syn" "$tmp/tests/manifest.txt"
count_parity "$syn" "$tmp/tests"
ck 0 "$n_missing" "orphan fixture has no missing"
ck 1 "$n_orphan" "orphan on disk detected"

echo "D) synthetic: missing listed suite is detected"
rm -f "$tmp/tests/test_orphan.sh"
printf 'test_a.sh\ntest_missing.sh\n' > "$tmp/tests/manifest.txt"
clean_list "$syn" "$tmp/tests/manifest.txt"
count_parity "$syn" "$tmp/tests"
ck 1 "$n_missing" "missing listed suite detected"
ck 0 "$n_orphan" "missing fixture has no orphan"
rm -rf "$tmp"
rm -f "$syn"

echo "E) runner fails when a listed suite is missing"
tmp=$(mktemp -d)
mkdir -p "$tmp/tests"
cp "$HERE/run_all.sh" "$tmp/tests/"
printf 'no_such_suite.sh\n' > "$tmp/tests/manifest.txt"
r=0
out="$(bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 1 "$r" "runner exits 1 on missing listed suite"
printf '%s' "$out" | grep -q "SOME SUITES FAILED" && ck 0 0 "failed-contract string" || ck 0 1 "failed-contract string"
rm -rf "$tmp"

echo "F) runner fail-closed on empty registry"
tmp=$(mktemp -d)
mkdir -p "$tmp/tests"
cp "$HERE/run_all.sh" "$tmp/tests/"
printf '# comment only\n\n' > "$tmp/tests/manifest.txt"
r=0
out="$(bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 1 "$r" "runner exits 1 on empty registry"
printf '%s' "$out" | grep -q "SOME SUITES FAILED" && ck 0 0 "empty-registry contract string" || ck 0 1 "empty-registry contract string"
rm -rf "$tmp"

echo "G) runner fail-closed on missing manifest"
tmp=$(mktemp -d)
mkdir -p "$tmp/tests"
cp "$HERE/run_all.sh" "$tmp/tests/"
r=0
out="$(bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 1 "$r" "runner exits 1 on missing manifest"
printf '%s' "$out" | grep -q "SOME SUITES FAILED" && ck 0 0 "missing-manifest contract string" || ck 0 1 "missing-manifest contract string"
rm -rf "$tmp"

echo "H) shard filter: default order, sorted round-robin, and failure propagation"
tmp=$(mktemp -d)
mkdir -p "$tmp/tests"
cp "$HERE/run_all.sh" "$tmp/tests/"
# Deliberately unordered, with CRLF, comments, blanks and no final newline.
printf 'test_e.sh\r\n# ignored\r\n\r\ntest_a.sh\ntest_d.sh\ntest_b.sh\ntest_c.sh' > "$tmp/tests/manifest.txt"
for suite in test_a.sh test_b.sh test_c.sh test_d.sh test_e.sh; do
  printf '%s\n' 'printf "%s\n" "${0##*/}" >> "$FLOW_SUITE_TEST_LOG"' > "$tmp/tests/$suite"
done
export FLOW_SUITE_TEST_LOG="$tmp/executed"
: > "$FLOW_SUITE_TEST_LOG"
r=0
out="$(bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 0 "$r" "unset shard runs full manifest"
ck "$(printf 'test_e.sh\ntest_a.sh\ntest_d.sh\ntest_b.sh\ntest_c.sh')" "$(cat "$FLOW_SUITE_TEST_LOG")" "default preserves manifest order"
: > "$FLOW_SUITE_TEST_LOG"
r=0
out="$(FLOW_SUITE_SHARD=1/1 bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 0 "$r" "single shard runs full manifest"
ck "$(printf 'test_a.sh\ntest_b.sh\ntest_c.sh\ntest_d.sh\ntest_e.sh')" "$(cat "$FLOW_SUITE_TEST_LOG")" "shard order is C-sorted"
: > "$tmp/union"
for shard in 1 2 3; do
  : > "$FLOW_SUITE_TEST_LOG"
  r=0
  out="$(FLOW_SUITE_SHARD="$shard/3" bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
  ck 0 "$r" "synthetic shard $shard/3 succeeds"
  cat "$FLOW_SUITE_TEST_LOG" >> "$tmp/union"
  case "$shard" in
    1) expected="$(printf 'test_a.sh\ntest_d.sh')" ;;
    2) expected="$(printf 'test_b.sh\ntest_e.sh')" ;;
    3) expected=test_c.sh ;;
  esac
  ck "$expected" "$(cat "$FLOW_SUITE_TEST_LOG")" "sorted round-robin shard $shard/3"
done
printf 'test_a.sh\ntest_b.sh\ntest_c.sh\ntest_d.sh\ntest_e.sh\n' > "$tmp/expected"
LC_ALL=C sort "$tmp/union" > "$tmp/actual"
r=0; cmp -s "$tmp/expected" "$tmp/actual" || r=$?
ck 0 "$r" "synthetic shards cover every suite exactly once"
printf 'test_a.sh\ntest_b.sh\ntest_c.sh\ntest_d.sh\ntest_e.sh\n' > "$tmp/tests/manifest.txt"
: > "$FLOW_SUITE_TEST_LOG"
r=0
out="$(FLOW_SUITE_SHARD=1/3 bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 0 "$r" "reordered manifest shard succeeds"
ck "$(printf 'test_a.sh\ntest_d.sh')" "$(cat "$FLOW_SUITE_TEST_LOG")" "manifest order cannot change shard membership"
printf 'exit 7\n' >> "$tmp/tests/test_a.sh"
: > "$FLOW_SUITE_TEST_LOG"
r=0
out="$(FLOW_SUITE_SHARD=1/3 bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 1 "$r" "selected suite failure fails shard"
ck "$(printf 'test_a.sh\ntest_d.sh')" "$(cat "$FLOW_SUITE_TEST_LOG")" "shard still runs later selected suites after failure"

echo "I) malformed and empty shards fail closed before executing suites"
for spec in '' / 1/ /3 0/3 1/0 4/3 a/3 1/b 1/2/3 -1/3 1/-3 '1 /3' 01/3 1/03 999999999999999999999999999999/3 1/999999999999999999999999999999; do
  : > "$FLOW_SUITE_TEST_LOG"
  r=0
  out="$(FLOW_SUITE_SHARD="$spec" bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
  ck 1 "$r" "invalid shard '$spec' exits 1"
  printf '%s' "$out" | grep -q 'invalid FLOW_SUITE_SHARD' && ck 0 0 "invalid shard '$spec' diagnostic" || ck 0 1 "invalid shard '$spec' diagnostic"
  ck '' "$(cat "$FLOW_SUITE_TEST_LOG")" "invalid shard '$spec' executes nothing"
done
r=0
out="$(FLOW_SUITE_SHARD=6/6 bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 1 "$r" "valid range selecting no suites fails closed"
printf '%s' "$out" | grep -q 'empty suite shard' && ck 0 0 "empty shard diagnostic" || ck 0 1 "empty shard diagnostic"
rm -rf "$tmp"

echo "J) live manifest: shard union equals registry with no omissions or duplicates"
tmp=$(mktemp -d)
mkdir -p "$tmp/tests"
cp "$HERE/run_all.sh" "$MANIFEST" "$tmp/tests/"
while IFS= read -r suite || [ -n "$suite" ]; do
  printf '%s\n' 'printf "%s\n" "${0##*/}" >> "$FLOW_SUITE_TEST_LOG"' > "$tmp/tests/$suite"
done < "$listed"
export FLOW_SUITE_TEST_LOG="$tmp/union"
: > "$FLOW_SUITE_TEST_LOG"
for shard in 1 2 3; do
  r=0
  out="$(FLOW_SUITE_SHARD="$shard/3" bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
  ck 0 "$r" "live-manifest fixture shard $shard/3 succeeds"
done
LC_ALL=C sort "$listed" > "$tmp/expected"
# Independent oracle: sorted multiset equality PLUS explicit duplicate rejection.
partition_complete() {
  LC_ALL=C sort "$1" > "$tmp/actual"
  uniq -d "$tmp/actual" > "$tmp/duplicates"
  cmp -s "$tmp/expected" "$tmp/actual" && [ ! -s "$tmp/duplicates" ]
}
r=0; partition_complete "$tmp/union" || r=$?
ck 0 "$r" "sound partition: complete exact-once live manifest passes"
first=''
{
  IFS= read -r first
  cat > "$tmp/dropped"
} < "$tmp/union"
r=0; partition_complete "$tmp/dropped" || r=$?
ck 1 "$r" "hollow partition: dropping a suite fails"
cp "$tmp/union" "$tmp/duplicated"
printf '%s\n' "$first" >> "$tmp/duplicated"
r=0; partition_complete "$tmp/duplicated" || r=$?
ck 1 "$r" "hollow partition: duplicating a suite fails"
cp "$tmp/dropped" "$tmp/replaced"
IFS= read -r replacement < "$tmp/dropped"
printf '%s\n' "$replacement" >> "$tmp/replaced"
r=0; partition_complete "$tmp/replaced" || r=$?
ck 1 "$r" "hollow partition: omission plus duplicate with unchanged count fails"

echo "K) Windows CI opt-in pins only the release suite to shard 2"
# A sorted round-robin oracle for the rest of the registry, independent of the runner.
LC_ALL=C sort "$listed" > "$tmp/sorted"
pinned="$tmp/pinned"
: > "$pinned"
for shard in 1 2 3; do
  FLOW_SUITE_TEST_LOG="$tmp/executed"
  : > "$FLOW_SUITE_TEST_LOG"
  r=0
  out="$(FLOW_SUITE_PIN_SYNC_RELEASE=1 FLOW_SUITE_SHARD="$shard/3" bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
  ck 0 "$r" "pinned fixture shard $shard/3 succeeds"
  LC_ALL=C sort "$FLOW_SUITE_TEST_LOG" > "$tmp/observed"
  awk -v shard="$shard" '
    $0 == "test_sync_release.sh" { if (shard == 2) print; next }
    (NR-1)%3+1 == shard { print }
  ' "$tmp/sorted" > "$tmp/wanted"
  r=0; cmp -s "$tmp/wanted" "$tmp/observed" || r=$?
  ck 0 "$r" "only release suite can change membership on shard $shard/3"
  cat "$FLOW_SUITE_TEST_LOG" >> "$pinned"
done
r=0; partition_complete "$pinned" || r=$?
ck 0 "$r" "pinned shards cover the manifest exactly once"
for spec in 1/1 1/2 2/4; do
  : > "$FLOW_SUITE_TEST_LOG"
  r=0
  out="$(FLOW_SUITE_PIN_SYNC_RELEASE=1 FLOW_SUITE_SHARD="$spec" bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
  ck 1 "$r" "pin refuses shard $spec"
  ck '' "$(cat "$FLOW_SUITE_TEST_LOG")" "pin refuses shard $spec before executing suites"
done
for pin in '' typo; do
  : > "$FLOW_SUITE_TEST_LOG"
  r=0
  out="$(FLOW_SUITE_PIN_SYNC_RELEASE="$pin" FLOW_SUITE_SHARD=1/3 bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
  ck 1 "$r" "pin refuses invalid value [$pin]"
  ck '' "$(cat "$FLOW_SUITE_TEST_LOG")" "pin refuses invalid value [$pin] before executing suites"
done
echo "L) weighted Windows map: exact union, fail-closed input, failure propagation"
cp "$HERE/windows-shards.tsv" "$tmp/tests/"
: > "$tmp/weighted"
for shard in 1 2 3 4; do
  : > "$FLOW_SUITE_TEST_LOG"
  r=0
  out="$(FLOW_SUITE_WINDOWS_WEIGHTED=1 FLOW_SUITE_SHARD="$shard/4" bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
  ck 0 "$r" "weighted fixture shard $shard/4 succeeds"
  test -s "$FLOW_SUITE_TEST_LOG"; ck 0 "$?" "weighted shard $shard/4 is nonempty"
  cat "$FLOW_SUITE_TEST_LOG" >> "$tmp/weighted"
done
r=0; partition_complete "$tmp/weighted" || r=$?
ck 0 "$r" "weighted shard union equals manifest with every suite once"

weighted_run_invalid() {
  local msg="$1"
  : > "$FLOW_SUITE_TEST_LOG"
  r=0
  out="$(FLOW_SUITE_WINDOWS_WEIGHTED=1 FLOW_SUITE_SHARD=1/4 bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
  ck 1 "$r" "$msg fails closed"
  ck '' "$(cat "$FLOW_SUITE_TEST_LOG")" "$msg starts no tests"
}
cp "$tmp/tests/windows-shards.tsv" "$tmp/clean-map"
for kind in extra missing duplicate empty-group malformed missing-map; do
  case "$kind" in
    extra) { cat "$tmp/clean-map"; printf 'test_not_registered.sh\t2\n'; } > "$tmp/tests/windows-shards.tsv" ;;
    missing) awk -F '\t' '!removed && $2==4 {removed=1; next} {print}' "$tmp/clean-map" > "$tmp/tests/windows-shards.tsv" ;;
    duplicate) awk -F '\t' 'NR==3 {first=$1} NR==4 {$0=first "\t" $2} {print}' "$tmp/clean-map" > "$tmp/tests/windows-shards.tsv" ;;
    empty-group) awk -F '\t' '$2==4 { $0=$1 "\t3" } {print}' "$tmp/clean-map" > "$tmp/tests/windows-shards.tsv" ;;
    malformed) { cat "$tmp/clean-map"; printf 'test_not_registered.sh\t5\tunexpected\n'; } > "$tmp/tests/windows-shards.tsv" ;;
    missing-map) rm -f "$tmp/tests/windows-shards.tsv" ;;
  esac
  weighted_run_invalid "$kind map"
done
cp "$tmp/clean-map" "$tmp/tests/windows-shards.tsv"
: > "$FLOW_SUITE_TEST_LOG"
r=0
out="$(FLOW_SUITE_WINDOWS_WEIGHTED=1 FLOW_SUITE_SHARD=1/3 bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 1 "$r" "weighted map refuses non-four shard mode"
ck '' "$(cat "$FLOW_SUITE_TEST_LOG")" "non-four mode starts no suites"
printf 'exit 7\n' >> "$tmp/tests/test_sync_release.sh"
: > "$FLOW_SUITE_TEST_LOG"
r=0
out="$(FLOW_SUITE_WINDOWS_WEIGHTED=1 FLOW_SUITE_SHARD=1/4 bash "$tmp/tests/run_all.sh" 2>&1)" || r=$?
ck 1 "$r" "weighted shard propagates suite failure"
grep -qxF test_sync_release.sh "$FLOW_SUITE_TEST_LOG"; ck 0 "$?" "weighted shard runs failing suite"
grep -qxF test_flow_card_lifecycle.sh "$FLOW_SUITE_TEST_LOG"; ck 0 "$?" "weighted shard still runs later suite"

rm -rf "$tmp"
unset FLOW_SUITE_TEST_LOG

rm -f "$listed"

echo "=== doc suite-count drift guard ==="
doc_count="$(grep -oE '[0-9]+ suite scripts' "$HERE/../docs/codebase-summary.md" | grep -oE '[0-9]+')"
manifest_count="$(grep -cE '^test_' "$MANIFEST")"
ck "$manifest_count" "$doc_count" "codebase-summary suite scripts count matches manifest ($manifest_count)"

rm -f "$listed"

echo "=== release consumer partition ==="
release_suite="$HERE/test_sync_release.sh"
tmp=$(mktemp -d)
FLOW_RELEASE_TEST_GROUP=all bash "$release_suite" --list-consumers > "$tmp/all"
printf '%s\n' sound release-crlf channel-drift release-exists release-auth release-forbidden release-http404 release-http500 release-network release-empty release-unexpected > "$tmp/original"
cmp -s "$tmp/all" "$tmp/original"; ck 0 "$?" "original eleven scenario identities retained"
(unset FLOW_RELEASE_TEST_GROUP; bash "$release_suite" --list-consumers) > "$tmp/default"
cmp -s "$tmp/all" "$tmp/default"; ck 0 "$?" "unset selector defaults to all"
FLOW_RELEASE_TEST_GROUP=all bash "$release_suite" --list-consumers unexpected > /dev/null 2>&1
ck 2 "$?" "extra arguments fail closed"
: > "$tmp/union"
for group in consumer-1 consumer-2 consumer-3; do
  FLOW_RELEASE_TEST_GROUP="$group" bash "$release_suite" --list-consumers > "$tmp/$group"
  ck 0 "$?" "$group selector succeeds"
  test -s "$tmp/$group"; ck 0 "$?" "$group is nonempty"
  cat "$tmp/$group" >> "$tmp/union"
done
LC_ALL=C sort "$tmp/all" > "$tmp/expected"
LC_ALL=C sort "$tmp/union" > "$tmp/actual"
cmp -s "$tmp/expected" "$tmp/actual"; ck 0 "$?" "consumer partition union exactly equals all"
ck 11 "$(wc -l < "$tmp/all" | tr -d ' ')" "all eleven existing scenarios retained"
ck 11 "$(sort -u "$tmp/union" | wc -l | tr -d ' ')" "no duplicate consumer scenarios"
FLOW_RELEASE_TEST_GROUP=core bash "$release_suite" --list-consumers > "$tmp/core"
ck 0 "$?" "core selector succeeds"
test ! -s "$tmp/core"; ck 0 "$?" "core does not duplicate consumer scenarios"
for group in '' consumer-0 consumer-4 typo; do
  FLOW_RELEASE_TEST_GROUP="$group" bash "$release_suite" --list-consumers > "$tmp/invalid" 2>&1
  ck 2 "$?" "invalid release selector fails closed: [$group]"
done
# A foreign selector must not silently bypass consumer coverage in CI.
python3 - "$HERE/../.github/workflows/ci.yml" <<'PYCI'
import sys
from pathlib import Path
s = Path(sys.argv[1]).read_text()
assert 'FLOW_RELEASE_TEST_GROUP=core bash tests/run_all.sh' in s
bash_suite = s.split('  bash-suite:', 1)[1].split('  release-consumers:', 1)[0]
import re
win = re.findall(r'- os: windows-latest\n +shard: ([0-9/]+)', bash_suite)
assert win == ['1/4', '2/4', '3/4', '4/4'], win
installer = "if: matrix.os == 'windows-latest' && matrix.shard == '1/4'"
assert bash_suite.count('name: Run PowerShell installer suite') == 1
assert bash_suite.count(installer) == 1
assert 'export FLOW_SUITE_WINDOWS_WEIGHTED=1' in bash_suite
assert 'export FLOW_SUITE_PIN_SYNC_RELEASE=' not in bash_suite
block = s.split('  release-consumers:', 1)[1].split('  # V1 replaces', 1)[0]
assert 'os: [ubuntu-latest, macos-latest, windows-latest]' in block
assert 'group: [consumer-1, consumer-2, consumer-3]' in block
assert 'FLOW_RELEASE_TEST_GROUP: ${{ matrix.group }}' in block
assert 'run: bash tests/test_sync_release.sh' in block
assert 'needs: [bash-suite, release-consumers,' in s
assert 'if: always()' in s.split('  all-checks-passed:', 1)[1]
PYCI
ck 0 "$?" "weighted matrix, single installer, OS consumer groups and aggregate gate stay mandatory"
rm -rf "$tmp"

echo
echo "RESULT: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
