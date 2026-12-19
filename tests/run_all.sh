#!/usr/bin/env bash
# Run every /flow test suite. Exit 0 only if all pass. Run: bash tests/run_all.sh
# Prints per-suite wall-clock seconds so CI timeouts can be diagnosed (Windows vs Linux).
# Suite registry: tests/manifest.txt (one filename per line; # comments / blanks skipped).
# Opt in with FLOW_SUITE_SHARD=i/n (1-based): C-sorted suites, round-robin.
# Unset preserves the manifest's serial order; explicitly empty is invalid.
# Windows CI may opt into a reviewed weighted map using FLOW_SUITE_WINDOWS_WEIGHTED=1.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
MANIFEST="$HERE/manifest.txt"
rc=0
n=0
if [ ! -f "$MANIFEST" ]; then
  echo "missing suite manifest: $MANIFEST" >&2
  echo "SOME SUITES FAILED"
  exit 1
fi
shard_i=0
shard_n=1
if [ "${FLOW_SUITE_SHARD+x}" = x ]; then
  if [[ "$FLOW_SUITE_SHARD" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]]; then
    shard_i="${BASH_REMATCH[1]}"
    shard_n="${BASH_REMATCH[2]}"
  fi
  # test also rejects integers outside the shell's supported numeric range.
  if [ "$shard_i" = 0 ] || ! [ "$shard_i" -le "$shard_n" ] 2>/dev/null; then
    echo "invalid FLOW_SUITE_SHARD='$FLOW_SUITE_SHARD': expected i/n with 1 <= i <= n" >&2
    echo "SOME SUITES FAILED"
    exit 1
  fi
fi

# CI opt-in: keep the longest Windows suite on shard 2 independent of its ordinal.
if [ "${FLOW_SUITE_PIN_SYNC_RELEASE+x}" = x ]; then
  if [ "$FLOW_SUITE_PIN_SYNC_RELEASE" != 1 ] || [ "$shard_n" != 3 ]; then
    echo "FLOW_SUITE_PIN_SYNC_RELEASE requires value 1 and FLOW_SUITE_SHARD=i/3" >&2
    echo "SOME SUITES FAILED"
    exit 1
  fi
fi

weighted=0
if [ "${FLOW_SUITE_WINDOWS_WEIGHTED+x}" = x ]; then
  if [ "$FLOW_SUITE_WINDOWS_WEIGHTED" != 1 ] || [ "$shard_n" != 4 ] ||
     [ "${FLOW_SUITE_PIN_SYNC_RELEASE+x}" = x ]; then
    echo "FLOW_SUITE_WINDOWS_WEIGHTED requires value 1, FLOW_SUITE_SHARD=i/4 and no legacy pin" >&2
    echo "SOME SUITES FAILED"
    exit 1
  fi
  weighted=1
fi

suite_list() {
  while IFS= read -r suite || [ -n "$suite" ]; do
    suite="${suite%$'\r'}"
    case "$suite" in
      ''|\#*) continue ;;
    esac
    printf '%s\n' "$suite"
  done < "$MANIFEST"
}

weighted_inputs() {
  local map="$HERE/windows-shards.tsv"
  [ -r "$map" ] || return 1
  # Compare the entire map against the canonical registry before running any suite.
  # Buffer names until validation succeeds, including groups other than this shard.
  LC_ALL=C awk -F '\t' -v shard="$shard_i" '
    { sub(/\r$/, "") }
    /^$/ || /^#/ { next }
    FILENAME == ARGV[1] {
      if (seen[$0]++) bad = 1
      next
    }
    {
      if (NF != 2 || $2 !~ /^[1-4]$/ || !($1 in seen) || mapped[$1]++) {
        bad = 1
        next
      }
      groups[$2]++
      if ($2 == shard) selected[++n] = $1
    }
    END {
      for (name in seen) if (mapped[name] != 1) bad = 1
      for (group = 1; group <= 4; group++) if (!groups[group]) bad = 1
      if (bad) exit 1
      for (i = 1; i <= n; i++) print selected[i]
    }
  ' "$MANIFEST" "$map"
}

if [ "$weighted" -eq 1 ]; then
  if ! weighted_selection="$(weighted_inputs)" || [ -z "$weighted_selection" ]; then
    echo "invalid Windows weighted map: expected four non-empty groups covering every registered suite exactly once" >&2
    echo "SOME SUITES FAILED"
    exit 1
  fi
fi

suite_inputs() {
  if [ "$weighted" -eq 1 ]; then
    printf '%s\n' "$weighted_selection"
  elif [ "$shard_i" -eq 0 ]; then
    suite_list
  else
    suite_list | LC_ALL=C sort
  fi
}
ordinal=0
total_t0=$(date +%s 2>/dev/null || echo 0)
while IFS= read -r suite || [ -n "$suite" ]; do
  ordinal=$((ordinal + 1))
  if [ "$shard_i" -ne 0 ] && [ "$weighted" -eq 0 ]; then
    selected_shard=$(((ordinal - 1) % shard_n + 1))
    if [ "${FLOW_SUITE_PIN_SYNC_RELEASE:-0}" = 1 ] && [ "$suite" = test_sync_release.sh ]; then
      selected_shard=2
    fi
    [ "$selected_shard" -eq "$shard_i" ] || continue
  fi
  n=$((n + 1))
  echo "==================== $suite ===================="
  t0=$(date +%s 2>/dev/null || echo 0)
  bash "$HERE/$suite" || rc=1
  t1=$(date +%s 2>/dev/null || echo 0)
  if [ "$t0" != 0 ] && [ "$t1" != 0 ]; then
    echo "---- $suite wall_s=$((t1 - t0)) ----"
  fi
  echo
done < <(suite_inputs)
if [ "$n" -eq 0 ]; then
  if [ "$shard_i" -ne 0 ] && [ "$ordinal" -ne 0 ]; then
    echo "empty suite shard: FLOW_SUITE_SHARD='$FLOW_SUITE_SHARD' ($ordinal registered suites)" >&2
  else
    echo "empty suite registry: $MANIFEST" >&2
  fi
  echo "SOME SUITES FAILED"
  exit 1
fi
total_t1=$(date +%s 2>/dev/null || echo 0)
if [ "$total_t0" != 0 ] && [ "$total_t1" != 0 ]; then
  echo "TOTAL wall_s=$((total_t1 - total_t0))"
fi
if [ "$rc" -eq 0 ]; then echo "ALL SUITES PASSED"; else echo "SOME SUITES FAILED"; fi
exit $rc
