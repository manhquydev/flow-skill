#!/usr/bin/env bash
# Ephemeral Windows Git Bash same-runner before/after benchmark for Issue #154.
# Standalone script (NOT registered in tests/manifest.txt).
# Compares exact baseline b42d002 flow.sh vs candidate 4358e80 flow.sh on the same
# runner using counterbalanced interleaved trials across all root-resolution topologies.
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"
AFTER_RUN="$REPO_ROOT/skills/flow/runner/flow.sh"
BASE_B64="$HERE/_b42d002_flow_sh.b64"

EXPECTED_BEFORE_SHA="9261cdf511f839f531ce190021ee43456d13033632597eaf15fbfd5c6193f004"
EXPECTED_AFTER_SHA="38251f99b09bf7e5c1238d6bade35d482a5ae731279e572186b07f00b9040fe0"
CANDIDATE_COMMIT="4358e80f9f051bbcde0f1fec0ba46965b0360896"
BASELINE_COMMIT="b42d0029af1237ee5aa2ff77a1a6a8e8d8d71bab"

OUT_PATH="bench-154-results.json"
while [ $# -gt 0 ]; do
  case "$1" in
    --out)
      [ $# -ge 2 ] || { echo "FAIL: --out requires a path argument" >&2; exit 1; }
      OUT_PATH="$2"
      shift 2
      ;;
    --out=*)
      OUT_PATH="${1#--out=}"
      shift
      ;;
    *)
      echo "FAIL: unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

case "$OUT_PATH" in
  /*|[A-Za-z]:/*|[A-Za-z]:\\*) OUT_ABS="$OUT_PATH" ;;
  *) OUT_ABS="$PWD/$OUT_PATH" ;;
esac

TRIALS="${BENCH_TRIALS:-5}"
case "$TRIALS" in
  ''|*[!0-9]*|0) echo "FAIL: BENCH_TRIALS must be a positive integer (got '$TRIALS')" >&2; exit 1 ;;
esac

[ -f "$BASE_B64" ] || { echo "FAIL: missing baseline payload: $BASE_B64" >&2; exit 1; }
[ -f "$AFTER_RUN" ] || { echo "FAIL: missing candidate flow.sh: $AFTER_RUN" >&2; exit 1; }

PY="$(command -v python3 || command -v python || true)"
[ -n "$PY" ] || { echo "FAIL: python3 or python is required" >&2; exit 1; }

BENCH_SB="$(mktemp -d)"
SUBST_DRV=""
cleanup() {
  if [ -n "${SUBST_DRV:-}" ]; then
    MSYS_NO_PATHCONV=1 subst "${SUBST_DRV}:" /d >/dev/null 2>&1 || true
  fi
  rm -rf "$BENCH_SB"
}
trap cleanup EXIT

# Materialize exact baseline b42d002 runner tree alongside copied skills/flow tree
cp -R "$REPO_ROOT/skills/flow" "$BENCH_SB/base_skill"
BEFORE_RUN="$BENCH_SB/base_skill/runner/flow.sh"

IS_WINDOWS=0
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) IS_WINDOWS=1 ;;
esac

if [ "$IS_WINDOWS" -eq 1 ]; then
  BASE_B64_PY="$(cygpath -m "$BASE_B64")"
  BEFORE_RUN_PY="$(cygpath -m "$BEFORE_RUN")"
  AFTER_RUN_PY="$(cygpath -m "$AFTER_RUN")"
else
  BASE_B64_PY="$BASE_B64"
  BEFORE_RUN_PY="$BEFORE_RUN"
  AFTER_RUN_PY="$AFTER_RUN"
fi

BEFORE_FLOW_SH_SHA256="$("$PY" -c '
import base64, hashlib, pathlib, sys
raw = base64.b64decode(pathlib.Path(sys.argv[1]).read_bytes())
pathlib.Path(sys.argv[2]).write_bytes(raw)
print(hashlib.sha256(raw).hexdigest())
' "$BASE_B64_PY" "$BEFORE_RUN_PY")"
chmod +x "$BEFORE_RUN"

AFTER_FLOW_SH_SHA256="$("$PY" -c '
import hashlib, pathlib, sys
raw = pathlib.Path(sys.argv[1]).read_bytes()
print(hashlib.sha256(raw).hexdigest())
' "$AFTER_RUN_PY")"

echo "BEFORE_FLOW_SH_SHA256=$BEFORE_FLOW_SH_SHA256"
echo "AFTER_FLOW_SH_SHA256=$AFTER_FLOW_SH_SHA256"

if [ "$BEFORE_FLOW_SH_SHA256" != "$EXPECTED_BEFORE_SHA" ]; then
  echo "FAIL: BEFORE_FLOW_SH_SHA256 mismatch (got $BEFORE_FLOW_SH_SHA256, expected $EXPECTED_BEFORE_SHA)" >&2
  exit 1
fi
if [ "$AFTER_FLOW_SH_SHA256" != "$EXPECTED_AFTER_SHA" ]; then
  echo "FAIL: AFTER_FLOW_SH_SHA256 mismatch (got $AFTER_FLOW_SH_SHA256, expected $EXPECTED_AFTER_SHA)" >&2
  exit 1
fi

ENV_UNAME="$(uname -a)"
echo "BENCH_ENV_UNAME=$ENV_UNAME"
echo "BENCH_ENV_BASH=$BASH_VERSION"

# Resolve exact absolute Git Bash executable path (never Windows System32 WSL bash.exe)
_is_valid_win_git_bash() {
  cand="$1"
  [ -n "$cand" ] || return 1
  case "$cand" in
    *[Ss]ystem32*|*[Ss][Yy][Ss][Ww][Oo][Ww]64*) return 1 ;;
  esac
  cand_u="$(cygpath -u "$cand" 2>/dev/null || true)"
  [ -n "$cand_u" ] && [ -f "$cand_u" ]
}

GIT_BASH_EXE=""
if [ "$IS_WINDOWS" -eq 1 ]; then
  command -v cygpath >/dev/null 2>&1 || { echo "FAIL: cygpath is required on Windows Git Bash" >&2; exit 1; }
  cand_from_bash="$(cygpath -w "$BASH")"
  case "$cand_from_bash" in
    *.exe|*.EXE) : ;;
    *)
      if _is_valid_win_git_bash "${cand_from_bash}.exe"; then
        cand_from_bash="${cand_from_bash}.exe"
      fi
      ;;
  esac
  if _is_valid_win_git_bash "$cand_from_bash"; then
    GIT_BASH_EXE="$cand_from_bash"
  else
    for fallback in \
      'C:\Program Files\Git\bin\bash.exe' \
      'C:\Program Files\Git\usr\bin\bash.exe'; do
      if _is_valid_win_git_bash "$fallback"; then
        GIT_BASH_EXE="$fallback"
        break
      fi
    done
  fi
  if [ -z "$GIT_BASH_EXE" ]; then
    echo "FAIL: could not locate non-System32 Git Bash executable (BASH=$BASH)" >&2
    exit 1
  fi
else
  GIT_BASH_EXE="$BASH"
  [ -x "$GIT_BASH_EXE" ] || { echo "FAIL: bash executable not found at $GIT_BASH_EXE" >&2; exit 1; }
fi

export GIT_BASH_EXE
echo "BENCH_GIT_BASH_EXE=$GIT_BASH_EXE"

# Build the test topologies under $BENCH_SB (note: $BENCH_SB itself has NO flow/ signature)
mkdir -p "$BENCH_SB/home"
mkdir -p "$BENCH_SB/outside/plain"
mkdir -p "$BENCH_SB/nested_proj/flow" "$BENCH_SB/nested_proj/apps/web/src/components"
printf '# 00\n## Gate\n- [x] ok\n' > "$BENCH_SB/nested_proj/flow/00-idea.md"
mkdir -p "$BENCH_SB/root_proj/flow" "$BENCH_SB/root_proj/sub/leaf"
printf '# 00\n## Gate\n- [x] ok\n' > "$BENCH_SB/root_proj/flow/00-idea.md"

DRV_ROOT_DIR=""
if [ "$IS_WINDOWS" -eq 1 ]; then
  if command -v subst >/dev/null 2>&1; then
    for L in Z Y X W V U T S R Q; do
      low="$(printf '%s' "$L" | tr 'A-Z' 'a-z')"
      if [ ! -d "/$low" ] && ! subst | grep -qi "^${L}:"; then
        wtarget="$(cygpath -w "$BENCH_SB/root_proj")"
        if MSYS_NO_PATHCONV=1 subst "${L}:" "$wtarget" >/dev/null 2>&1; then
          SUBST_DRV="$L"
          DRV_ROOT_DIR="/$low"
          break
        fi
      fi
    done
  fi
fi
echo "BENCH_SUBST_DRIVE_ROOT=${DRV_ROOT_DIR:-unavailable}"

# Quick 1-shot AFTER xtrace //* probe check (outside/plain and CWD=/)
find_unc() {
  printf '%s\n' "$1" | grep -E "(^|[[:space:]'\"])//(flow|cards|\.flow|\.claude|\.agents|MODE|RETRO\.md|DEBT\.md|PROJECT_TYPE)([/'\"[[:space:]]|$)" || true
}

xa_out="$(cd "$BENCH_SB/outside/plain" && unset FLOW_PROJECT_ROOT && HOME="$BENCH_SB/home" FLOW_LOG_DISABLE=1 "$BASH" -x "$AFTER_RUN" doctor --list 2>&1)"
xa_slash="$(cd / && unset FLOW_PROJECT_ROOT && HOME="$BENCH_SB/home" FLOW_LOG_DISABLE=1 "$BASH" -x "$AFTER_RUN" doctor --list 2>&1)"
unc_out_count="$(find_unc "$xa_out" | grep -c . || true)"
unc_slash_count="$(find_unc "$xa_slash" | grep -c . || true)"
AFTER_UNC_PROBES=$((unc_out_count + unc_slash_count))
echo "AFTER_OUTSIDE_UNC_PROBES=$unc_out_count"
echo "AFTER_SLASH_UNC_PROBES=$unc_slash_count"
echo "AFTER_UNC_PROBES=$AFTER_UNC_PROBES"
if [ "$AFTER_UNC_PROBES" -ne 0 ]; then
  echo "FAIL: AFTER xtrace detected $AFTER_UNC_PROBES unintended // probes" >&2
  find_unc "$xa_out" >&2
  find_unc "$xa_slash" >&2
  exit 1
fi

# Convert runner/HOME/CWD/out paths for native Win32 Python subprocess.run on Windows.
# Write verbatim POSIX/MSYS paths to a file so MSYS2 env-var conversion never rewrites
# leading-/ paths (e.g. /tmp/... -> C:/Users/... or /z -> Z:/) when spawning Win32 Python.
POSIX_OUTSIDE_ROOT="$BENCH_SB/outside/plain"
POSIX_NESTED_ROOT="$BENCH_SB/nested_proj"
POSIX_VALID_ROOT="$BENCH_SB/root_proj"
POSIX_DRV_ROOT="$DRV_ROOT_DIR"

EXP_OUTSIDE_PWD="$(cd "$BENCH_SB/outside/plain" && pwd -P)"
EXP_NESTED_PWD="$(cd "$BENCH_SB/nested_proj" && pwd -P)"
EXP_VALID_PWD="$(cd "$BENCH_SB/root_proj" && pwd -P)"

if [ "$IS_WINDOWS" -eq 1 ]; then
  BEFORE_RUN_ARG="$(cygpath -m "$BEFORE_RUN")"
  AFTER_RUN_ARG="$(cygpath -m "$AFTER_RUN")"
  HOME_ARG="$(cygpath -m "$BENCH_SB/home")"
  OUT_ARG="$(cygpath -m "$OUT_ABS")"
  WIN_CWD_OUTSIDE="$(cygpath -w "$BENCH_SB/outside/plain")"
  WIN_CWD_NESTED="$(cygpath -w "$BENCH_SB/nested_proj/apps/web/src/components")"
  WIN_CWD_ROOT="$(cygpath -w "$BENCH_SB/root_proj")"
  CYG_U_OUTSIDE="$(cygpath -u "$WIN_CWD_OUTSIDE")"
  CYG_M_OUTSIDE="$(cygpath -m "$BENCH_SB/outside/plain")"
  CYG_U_NESTED="$(cygpath -u "$(cygpath -w "$BENCH_SB/nested_proj")")"
  CYG_M_NESTED="$(cygpath -m "$BENCH_SB/nested_proj")"
  CYG_U_VALID="$(cygpath -u "$WIN_CWD_ROOT")"
  CYG_M_VALID="$(cygpath -m "$BENCH_SB/root_proj")"
  if [ -n "$SUBST_DRV" ]; then
    WIN_CWD_DRV_ROOT="${SUBST_DRV}:\\"
    WIN_CWD_DRV_NESTED="${SUBST_DRV}:\\sub\\leaf"
    CYG_U_DRV="$(cygpath -u "$WIN_CWD_DRV_ROOT" | sed 's:/*$::')"
    CYG_M_DRV="$(cygpath -m "$WIN_CWD_DRV_ROOT" | sed 's:/*$::')"
  else
    WIN_CWD_DRV_ROOT=""
    WIN_CWD_DRV_NESTED=""
    CYG_U_DRV=""
    CYG_M_DRV=""
  fi
  POSIX_CFG_ARG="$(cygpath -m "$BENCH_SB/posix_paths.txt")"
else
  BEFORE_RUN_ARG="$BEFORE_RUN"
  AFTER_RUN_ARG="$AFTER_RUN"
  HOME_ARG="$BENCH_SB/home"
  OUT_ARG="$OUT_ABS"
  WIN_CWD_OUTSIDE="$BENCH_SB/outside/plain"
  WIN_CWD_NESTED="$BENCH_SB/nested_proj/apps/web/src/components"
  WIN_CWD_ROOT="$BENCH_SB/root_proj"
  WIN_CWD_DRV_ROOT=""
  WIN_CWD_DRV_NESTED=""
  CYG_U_OUTSIDE="$EXP_OUTSIDE_PWD"
  CYG_M_OUTSIDE="$POSIX_OUTSIDE_ROOT"
  CYG_U_NESTED="$EXP_NESTED_PWD"
  CYG_M_NESTED="$POSIX_NESTED_ROOT"
  CYG_U_VALID="$EXP_VALID_PWD"
  CYG_M_VALID="$POSIX_VALID_ROOT"
  CYG_U_DRV=""
  CYG_M_DRV=""
  POSIX_CFG_ARG="$BENCH_SB/posix_paths.txt"
fi

cat > "$BENCH_SB/posix_paths.txt" <<CFGEOF
POSIX_OUTSIDE_ROOT=$POSIX_OUTSIDE_ROOT
EXP_OUTSIDE_PWD=$EXP_OUTSIDE_PWD
CYG_U_OUTSIDE=$CYG_U_OUTSIDE
CYG_M_OUTSIDE=$CYG_M_OUTSIDE
POSIX_NESTED_ROOT=$POSIX_NESTED_ROOT
EXP_NESTED_PWD=$EXP_NESTED_PWD
CYG_U_NESTED=$CYG_U_NESTED
CYG_M_NESTED=$CYG_M_NESTED
POSIX_VALID_ROOT=$POSIX_VALID_ROOT
EXP_VALID_PWD=$EXP_VALID_PWD
CYG_U_VALID=$CYG_U_VALID
CYG_M_VALID=$CYG_M_VALID
POSIX_DRV_ROOT=$POSIX_DRV_ROOT
CYG_U_DRV=$CYG_U_DRV
CYG_M_DRV=$CYG_M_DRV
CFGEOF

export CANDIDATE_COMMIT BASELINE_COMMIT BEFORE_FLOW_SH_SHA256 AFTER_FLOW_SH_SHA256
export ENV_UNAME BASH_VERSION GIT_BASH_EXE TRIALS AFTER_UNC_PROBES
export BEFORE_RUN_ARG AFTER_RUN_ARG HOME_ARG OUT_ARG POSIX_CFG_ARG
export WIN_CWD_OUTSIDE WIN_CWD_NESTED WIN_CWD_ROOT WIN_CWD_DRV_ROOT WIN_CWD_DRV_NESTED

"$PY" - <<'PYEOF'
import json
import os
import pathlib
import statistics
import subprocess
import sys
import time

git_bash_exe = os.environ["GIT_BASH_EXE"]
before_run = os.environ["BEFORE_RUN_ARG"]
after_run = os.environ["AFTER_RUN_ARG"]
home_arg = os.environ["HOME_ARG"]
out_arg = os.environ["OUT_ARG"]
trials = int(os.environ["TRIALS"])

cfg = {}
for line in pathlib.Path(os.environ["POSIX_CFG_ARG"]).read_text(encoding="utf-8").splitlines():
    if "=" in line:
        k, v = line.split("=", 1)
        cfg[k] = v

drv_root = cfg.get("POSIX_DRV_ROOT", "")

if not os.path.isfile(git_bash_exe):
    raise RuntimeError(f"GIT_BASH_EXE does not exist: {git_bash_exe}")
if "system32" in git_bash_exe.lower():
    raise RuntimeError(f"GIT_BASH_EXE points to System32 (WSL launcher): {git_bash_exe}")

def base_env():
    env = dict(os.environ)
    env.pop("FLOW_PROJECT_ROOT", None)
    env.pop("PWD", None)
    env.pop("OLDPWD", None)
    env["HOME"] = home_arg
    env["FLOW_LOG_DISABLE"] = "1"
    return env

def bash_pwd(cwd):
    p = subprocess.run(
        [git_bash_exe, "-c", "pwd -P"],
        cwd=cwd,
        env=base_env(),
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        timeout=60,
    )
    if p.returncode != 0:
        raise RuntimeError(f"Failed to probe bash pwd in {cwd}: rc={p.returncode} out={p.stdout!r}")
    return p.stdout.strip().splitlines()[-1].strip()

def run_once(runner, cwd, args):
    t0 = time.perf_counter()
    p = subprocess.run(
        [git_bash_exe, runner, *args],
        cwd=cwd,
        env=base_env(),
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        timeout=180,
    )
    dt_ms = round((time.perf_counter() - t0) * 1000.0, 2)
    if p.returncode != 0:
        raise RuntimeError(
            f"Command failed rc={p.returncode} runner={runner} cwd={cwd} args={args}:\n{p.stdout}"
        )
    return dt_ms, p.stdout

def accept_roots(*candidates):
    vals = []
    for v in candidates:
        if v and v not in vals:
            vals.append(v)
    return vals

# Resolve the exact POSIX root that child Git Bash observes for each Win32/POSIX cwd
obs_outside = bash_pwd(os.environ["WIN_CWD_OUTSIDE"])
obs_root = bash_pwd(os.environ["WIN_CWD_ROOT"])
obs_nested_cwd = bash_pwd(os.environ["WIN_CWD_NESTED"])
obs_nested_root = obs_nested_cwd
for _ in range(4):
    obs_nested_root = obs_nested_root.rsplit("/", 1)[0]

outside_roots = accept_roots(
    cfg.get("POSIX_OUTSIDE_ROOT"),
    cfg.get("EXP_OUTSIDE_PWD"),
    cfg.get("CYG_U_OUTSIDE"),
    cfg.get("CYG_M_OUTSIDE"),
    obs_outside,
)
nested_roots = accept_roots(
    cfg.get("POSIX_NESTED_ROOT"),
    cfg.get("EXP_NESTED_PWD"),
    cfg.get("CYG_U_NESTED"),
    cfg.get("CYG_M_NESTED"),
    obs_nested_root,
)
valid_roots = accept_roots(
    cfg.get("POSIX_VALID_ROOT"),
    cfg.get("EXP_VALID_PWD"),
    cfg.get("CYG_U_VALID"),
    cfg.get("CYG_M_VALID"),
    obs_root,
)

def check_outside_status(out):
    if "starting a new Flow project at" not in out:
        return False, "missing 'starting a new Flow project at'"
    if "outside/plain" not in out:
        return False, "missing 'outside/plain'"
    matched_new = [r for r in outside_roots if f"starting a new Flow project at {r}" in out]
    matched_proj = [r for r in outside_roots if f"project: {r}" in out]
    if not matched_new or not matched_proj:
        return False, f"expected exact new root in {outside_roots}"
    return True, f"new root matched {matched_proj[0]}"

def check_outside_doctor_list(out):
    if "install_homes" not in out:
        return False, "missing 'install_homes' in doctor --list"
    return True, "doctor --list contains install_homes"

def check_nested_status(out):
    if "using flow root" not in out:
        return False, "missing 'using flow root'"
    if "00-idea" not in out:
        return False, "missing '00-idea'"
    matched_use = [r for r in nested_roots if f"using flow root {r}" in out]
    matched_proj = [r for r in nested_roots if f"project: {r}" in out]
    if not matched_use or not matched_proj:
        return False, f"expected adopted root in {nested_roots}"
    return True, f"adopted ancestor root {matched_proj[0]} at stage 00-idea"

def check_valid_root_status(out):
    if "00-idea" not in out:
        return False, "missing '00-idea'"
    if "using flow root" in out:
        return False, "unexpected 'using flow root' on direct project root"
    if "starting a new Flow project" in out:
        return False, "unexpected 'starting a new Flow project' on direct project root"
    matched = [r for r in valid_roots if f"project: {r}" in out]
    if not matched:
        return False, f"expected direct root in {valid_roots}"
    return True, f"direct root matched {matched[0]} at stage 00-idea"

scenarios = [
    ("outside_project_status", os.environ["WIN_CWD_OUTSIDE"], ["status"], check_outside_status),
    ("outside_project_doctor_list", os.environ["WIN_CWD_OUTSIDE"], ["doctor", "--list"], check_outside_doctor_list),
    ("nested_4lvl_status", os.environ["WIN_CWD_NESTED"], ["status"], check_nested_status),
    ("valid_root_status", os.environ["WIN_CWD_ROOT"], ["status"], check_valid_root_status),
]

if drv_root:
    obs_drv = bash_pwd(os.environ["WIN_CWD_DRV_ROOT"])
    drv_roots = accept_roots(
        drv_root,
        cfg.get("CYG_U_DRV"),
        cfg.get("CYG_M_DRV"),
        obs_drv,
    )

    def check_drv_direct_status(out):
        if "00-idea" not in out:
            return False, "missing '00-idea'"
        matched_proj = [r for r in drv_roots if f"project: {r}" in out]
        if not matched_proj:
            return False, f"missing 'project: <drv>' in {drv_roots}"
        if "using flow root" in out or "starting a new Flow project" in out:
            return False, "unexpected walk/new-project note on direct drive root"
        return True, f"direct drive root matched project: {matched_proj[0]} at stage 00-idea"

    def check_drv_nested_status(out):
        if "00-idea" not in out:
            return False, "missing '00-idea'"
        matched_use = [r for r in drv_roots if f"using flow root {r}" in out]
        matched_proj = [r for r in drv_roots if f"project: {r}" in out]
        if not matched_use or not matched_proj:
            return False, f"missing adopted drive root in {drv_roots}"
        return True, f"nested drive root adopted {matched_proj[0]} at stage 00-idea"

    scenarios.append((
        "windows_drive_root_direct_status",
        os.environ["WIN_CWD_DRV_ROOT"],
        ["status"],
        check_drv_direct_status,
    ))
    scenarios.append((
        "windows_drive_root_nested_status",
        os.environ["WIN_CWD_DRV_NESTED"],
        ["status"],
        check_drv_nested_status,
    ))

# Warmup 1 fast rooted call each so disk/process caches are equal
run_once(before_run, os.environ["WIN_CWD_ROOT"], ["doctor", "--list"])
run_once(after_run, os.environ["WIN_CWD_ROOT"], ["doctor", "--list"])

report = {
    "candidate_commit": os.environ["CANDIDATE_COMMIT"],
    "baseline_commit": os.environ["BASELINE_COMMIT"],
    "before_flow_sh_sha256": os.environ["BEFORE_FLOW_SH_SHA256"],
    "after_flow_sh_sha256": os.environ["AFTER_FLOW_SH_SHA256"],
    "env_uname": os.environ["ENV_UNAME"],
    "bash_version": os.environ["BASH_VERSION"],
    "git_bash_exe": git_bash_exe,
    "subst_drive_root": drv_root if drv_root else None,
    "trials_per_version": trials,
    "after_unc_probes": int(os.environ["AFTER_UNC_PROBES"]),
    "root_checks_all_passed": True,
    "scenarios": {},
}

all_ok = True
for name, cwd, args, checker in scenarios:
    b_times = []
    a_times = []
    check_ok = True
    check_summaries = []
    for i in range(trials):
        if i % 2 == 0:
            bt, bout = run_once(before_run, cwd, args)
            at, aout = run_once(after_run, cwd, args)
        else:
            at, aout = run_once(after_run, cwd, args)
            bt, bout = run_once(before_run, cwd, args)
        b_times.append(bt)
        a_times.append(at)
        b_ok, b_msg = checker(bout)
        a_ok, a_msg = checker(aout)
        if not b_ok or not a_ok:
            check_ok = False
            all_ok = False
            raise RuntimeError(
                f"Root check FAILED for {name} trial {i}: "
                f"before=({b_ok}, {b_msg}) after=({a_ok}, {a_msg})\n"
                f"--- BEFORE ---\n{bout}\n--- AFTER ---\n{aout}"
            )
        if i == 0:
            check_summaries.append(f"before: {b_msg}; after: {a_msg}")

    b_med = round(statistics.median(b_times), 2)
    a_med = round(statistics.median(a_times), 2)
    delta_ms = round(a_med - b_med, 2)
    delta_pct = round(((a_med - b_med) / b_med) * 100.0, 2) if b_med > 0 else 0.0
    speedup = round(b_med / a_med, 2) if a_med > 0 else None

    report["scenarios"][name] = {
        "cwd": cwd,
        "cmd": " ".join(args),
        "before_trials_ms": b_times,
        "after_trials_ms": a_times,
        "before_median_ms": b_med,
        "after_median_ms": a_med,
        "delta_ms": delta_ms,
        "delta_pct": delta_pct,
        "speedup_x": speedup,
        "root_check_passed": check_ok,
        "root_check_summary": check_summaries[0] if check_summaries else "ok",
    }

report["root_checks_all_passed"] = all_ok

out_file = pathlib.Path(out_arg)
out_file.parent.mkdir(parents=True, exist_ok=True)
formatted = json.dumps(report, indent=2)
out_file.write_text(formatted + "\n", encoding="utf-8")

print("=== BENCH_154_JSON_START ===")
print(formatted)
print("=== BENCH_154_JSON_END ===")

if not all_ok:
    sys.exit(1)
PYEOF
