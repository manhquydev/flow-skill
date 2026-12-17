#!/usr/bin/env bash
# Ephemeral Windows Git Bash same-runner before/after benchmark for Issue #154.
# Runs >= 3 (N=5) interleaved trials of BEFORE (b42d002 flow.sh) vs AFTER (#154 flow.sh)
# on the exact same runner across:
#   1) nested directory inside a Flow project (4 levels deep -> adopts ancestor)
#   2) project placed at a valid root (direct project root + Windows subst drive root if available)
#   3) standalone directory outside any Flow project (FLOW_PROJECT_ROOT unset -> walks to root)
# Plus bash -x mechanical verification of unintended leading-// probes.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
AFTER_RUN="$HERE/../skills/flow/runner/flow.sh"
BASE_B64="$HERE/_b42d002_flow_sh.b64"

BENCH_SB="$(mktemp -d)"
cleanup() {
  if [ -n "${SUBST_DRV:-}" ]; then
    subst "${SUBST_DRV}:" /d >/dev/null 2>&1 || cmd //c "subst ${SUBST_DRV}: /d" >/dev/null 2>&1 || true
  fi
  rm -rf "$BENCH_SB"
}
trap cleanup EXIT

# Materialize exact baseline b42d002 runner tree next to real templates/harness/attestations
cp -R "$HERE/../skills/flow" "$BENCH_SB/base_skill"
PY="$(command -v python3 || command -v python)"
"$PY" -c '
import base64, hashlib, pathlib, sys
raw = base64.b64decode(pathlib.Path(sys.argv[1]).read_bytes())
pathlib.Path(sys.argv[2]).write_bytes(raw)
print("BEFORE_FLOW_SH_SHA256=" + hashlib.sha256(raw).hexdigest())
' "$BASE_B64" "$BENCH_SB/base_skill/runner/flow.sh"
chmod +x "$BENCH_SB/base_skill/runner/flow.sh"
BEFORE_RUN="$BENCH_SB/base_skill/runner/flow.sh"

"$PY" -c '
import hashlib, pathlib, sys
raw = pathlib.Path(sys.argv[1]).read_bytes()
print("AFTER_FLOW_SH_SHA256=" + hashlib.sha256(raw).hexdigest())
' "$AFTER_RUN"

echo "BENCH_ENV_UNAME=$(uname -a)"
echo "BENCH_ENV_BASH=$BASH_VERSION"

# Build the 3 test topologies under $BENCH_SB (note: $BENCH_SB itself has NO flow/ signature)
mkdir -p "$BENCH_SB/home"
# 1. Nested project
mkdir -p "$BENCH_SB/nested_proj/flow" "$BENCH_SB/nested_proj/apps/web/src/components"
printf '# 00\n## Gate\n- [x] ok\n' > "$BENCH_SB/nested_proj/flow/00-idea.md"

# 2. Valid root project (and Windows subst drive root if on Windows)
mkdir -p "$BENCH_SB/root_proj/flow" "$BENCH_SB/root_proj/sub/leaf"
printf '# 00\n## Gate\n- [x] ok\n' > "$BENCH_SB/root_proj/flow/00-idea.md"

SUBST_DRV=""
DRV_ROOT_DIR=""
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    if command -v subst >/dev/null 2>&1 && command -v cygpath >/dev/null 2>&1; then
      for L in Z Y X W V U T S R Q; do
        low="$(printf '%s' "$L" | tr 'A-Z' 'a-z')"
        if [ ! -d "/$low" ] && ! subst | grep -qi "^${L}:"; then
          wtarget="$(cygpath -w "$BENCH_SB/root_proj")"
          if subst "${L}:" "$wtarget" >/dev/null 2>&1; then
            SUBST_DRV="$L"
            DRV_ROOT_DIR="/$low"
            break
          fi
        fi
      done
    fi
    ;;
esac
echo "BENCH_SUBST_DRIVE_ROOT=${DRV_ROOT_DIR:-unavailable}"

# 3. Outside any Flow project (no flow/ signature in CWD or any ancestor up to /)
mkdir -p "$BENCH_SB/outside/plain"

# Xtrace // probe audit on BEFORE vs AFTER
find_unc() {
  printf '%s\n' "$1" | grep -E "(^|[[:space:]'\"])//(flow|cards|\.flow|\.claude|\.agents|MODE|RETRO\.md|DEBT\.md|PROJECT_TYPE)([/'\"[[:space:]]|$)" || true
}

echo "=== XTRACE_UNC_AUDIT_START ==="
xb_out="$(cd "$BENCH_SB/outside/plain" && unset FLOW_PROJECT_ROOT && HOME="$BENCH_SB/home" FLOW_LOG_DISABLE=1 bash -x "$BEFORE_RUN" doctor --list 2>&1)"
xa_out="$(cd "$BENCH_SB/outside/plain" && unset FLOW_PROJECT_ROOT && HOME="$BENCH_SB/home" FLOW_LOG_DISABLE=1 bash -x "$AFTER_RUN" doctor --list 2>&1)"
xa_nest="$(cd "$BENCH_SB/nested_proj/apps/web/src/components" && unset FLOW_PROJECT_ROOT && HOME="$BENCH_SB/home" FLOW_LOG_DISABLE=1 bash -x "$AFTER_RUN" status 2>&1)"
xa_root="$(cd "$BENCH_SB/root_proj" && unset FLOW_PROJECT_ROOT && HOME="$BENCH_SB/home" FLOW_LOG_DISABLE=1 bash -x "$AFTER_RUN" status 2>&1)"
xa_slash="$(cd / && unset FLOW_PROJECT_ROOT && HOME="$BENCH_SB/home" FLOW_LOG_DISABLE=1 bash -x "$AFTER_RUN" doctor --list 2>&1)"

echo "BEFORE_OUTSIDE_UNC_PROBES:"
find_unc "$xb_out" | sed 's/^/  /'
echo "AFTER_OUTSIDE_UNC_COUNT=$(find_unc "$xa_out" | grep -c . || true)"
echo "AFTER_NESTED_UNC_COUNT=$(find_unc "$xa_nest" | grep -c . || true)"
echo "AFTER_VALID_ROOT_UNC_COUNT=$(find_unc "$xa_root" | grep -c . || true)"
echo "AFTER_SLASH_ROOT_UNC_COUNT=$(find_unc "$xa_slash" | grep -c . || true)"
if [ -n "$DRV_ROOT_DIR" ]; then
  xa_drv_root="$(cd "$DRV_ROOT_DIR" && unset FLOW_PROJECT_ROOT && HOME="$BENCH_SB/home" FLOW_LOG_DISABLE=1 bash -x "$AFTER_RUN" status 2>&1)"
  xa_drv_nest="$(cd "$DRV_ROOT_DIR/sub/leaf" && unset FLOW_PROJECT_ROOT && HOME="$BENCH_SB/home" FLOW_LOG_DISABLE=1 bash -x "$AFTER_RUN" status 2>&1)"
  echo "AFTER_SubstDriveRoot_UNC_COUNT=$(find_unc "$xa_drv_root" | grep -c . || true)"
  echo "AFTER_SubstDriveNested_UNC_COUNT=$(find_unc "$xa_drv_nest" | grep -c . || true)"
  printf '%s\n' "$xa_drv_nest" | grep -q "project: $DRV_ROOT_DIR" || { echo "FAIL: subst drive nested adoption mismatch"; exit 1; }
fi
[ "$(find_unc "$xa_out" | grep -c . || true)" -eq 0 ] || { echo "FAIL: AFTER outside still probed //"; exit 1; }
[ "$(find_unc "$xa_slash" | grep -c . || true)" -eq 0 ] || { echo "FAIL: AFTER CWD=/ still probed //"; exit 1; }
echo "=== XTRACE_UNC_AUDIT_END ==="

# Run N=5 interleaved BEFORE vs AFTER trials per scenario via Python monotonic timer
export BEFORE_RUN AFTER_RUN BENCH_SB DRV_ROOT_DIR
"$PY" - <<'PYEOF'
import json, os, statistics, subprocess, time

before_run = os.environ["BEFORE_RUN"]
after_run = os.environ["AFTER_RUN"]
sb = os.environ["BENCH_SB"]
drv = os.environ.get("DRV_ROOT_DIR", "")
home = os.path.join(sb, "home")

scenarios = [
    ("outside_project_status", os.path.join(sb, "outside", "plain"), ["status"]),
    ("outside_project_doctor_list", os.path.join(sb, "outside", "plain"), ["doctor", "--list"]),
    ("nested_4lvl_status", os.path.join(sb, "nested_proj", "apps", "web", "src", "components"), ["status"]),
    ("valid_root_status", os.path.join(sb, "root_proj"), ["status"]),
]
if drv:
    scenarios.append(("windows_drive_root_direct_status", drv, ["status"]))
    scenarios.append(("windows_drive_root_nested_status", os.path.join(drv, "sub", "leaf"), ["status"]))

def run_once(runner, cwd, args):
    env = dict(os.environ)
    env.pop("FLOW_PROJECT_ROOT", None)
    env["HOME"] = home
    env["FLOW_LOG_DISABLE"] = "1"
    t0 = time.perf_counter()
    p = subprocess.run(
        ["bash", runner, *args],
        cwd=cwd,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    dt_ms = round((time.perf_counter() - t0) * 1000.0, 2)
    if p.returncode != 0:
        raise RuntimeError(f"Command failed rc={p.returncode}: {p.stdout}")
    return dt_ms, p.stdout

# Warmup 1 fast rooted call each so disk cache is equal
run_once(before_run, os.path.join(sb, "root_proj"), ["doctor", "--list"])
run_once(after_run, os.path.join(sb, "root_proj"), ["doctor", "--list"])

TRIALS = 5
report = {"trials_per_version": TRIALS, "scenarios": {}}

for name, cwd, args in scenarios:
    b_times = []
    a_times = []
    for i in range(TRIALS):
        # Counterbalance order across trials (even: B->A, odd: A->B)
        if i % 2 == 0:
            bt, bout = run_once(before_run, cwd, args)
            at, aout = run_once(after_run, cwd, args)
        else:
            at, aout = run_once(after_run, cwd, args)
            bt, bout = run_once(before_run, cwd, args)
        b_times.append(bt)
        a_times.append(at)
    b_med = round(statistics.median(b_times), 2)
    a_med = round(statistics.median(a_times), 2)
    speedup = round(b_med / a_med, 2) if a_med > 0 else None
    delta_pct = round(((a_med - b_med) / b_med) * 100.0, 2) if b_med > 0 else 0.0
    report["scenarios"][name] = {
        "cwd": cwd,
        "cmd": " ".join(args),
        "before_trials_ms": b_times,
        "after_trials_ms": a_times,
        "before_median_ms": b_med,
        "after_median_ms": a_med,
        "delta_ms": round(a_med - b_med, 2),
        "delta_pct": delta_pct,
        "speedup_x": speedup,
    }

print("=== BENCH_154_JSON_START ===")
print(json.dumps(report, indent=2))
print("=== BENCH_154_JSON_END ===")
PYEOF