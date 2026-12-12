#!/usr/bin/env bash
# Offline runtime diagnostic. Run using each distribution's original Bash.
# No FlowSkill eval/auth commands, network calls, raw PATH or inherited output.
set -u
fixture_forward_tool() { # destination, command name, original executable
  printf '#!/bin/bash\nexec %q "$@"\n' "$3" > "$1/$2"
  chmod +x "$1/$2"
}
LC_ALL=C
export LC_ALL
origin="$(type -P bash)" || exit 2
original_dirname="$(type -P dirname)" || exit 2
dir="$(mktemp -d)" || exit 2
trap 'rm -rf -- "$dir"' EXIT
normal=1
"$origin" --noprofile --norc -c 'builtin true' >/dev/null 2>&1 && normal=0
printf 'probe_v1\n'
printf 'host=%s\n' "$(uname -s)"
printf 'bash_version=%s\n' "$BASH_VERSION"
git --version 2>/dev/null || :
printf 'unrestricted_bash_rc=%d\n' "$normal"
copy_fail=0
# Match existing no-timeout fixtures; count failures without logging individual paths.
for d in /usr/bin /bin; do
  [ -d "$d" ] || continue
  for f in "$d"/*; do
    [ -e "$f" ] || continue
    b="$(basename "$f")"
    case "$b" in timeout|timeout.exe|gtimeout|gtimeout.exe) continue ;; esac
    [ -e "$dir/$b" ] || ln -s "$f" "$dir/$b" 2>/dev/null || cp "$f" "$dir/$b" 2>/dev/null || copy_fail=$((copy_fail + 1))
  done
done
printf 'fixture_copy_fail_count=%d\n' "$copy_fail"
present=0; [ ! -e "$dir/bash" ] && [ ! -e "$dir/bash.exe" ] || present=1
resolved=0; PATH="$dir" command -v bash >/dev/null 2>&1 && resolved=1
printf 'fixture_bash_present=%d\nfixture_bash_resolved=%d\n' "$present" "$resolved"
absolute_rc=0; PATH="$dir" "$origin" --noprofile --norc -c 'builtin true' >/dev/null 2>&1 || absolute_rc=$?
bare_rc=0; PATH="$dir" bash --noprofile --norc -c 'builtin true' >/dev/null 2>&1 || bare_rc=$?
printf 'isolated_original_bash_rc=%d\nisolated_fixture_bash_rc=%d\n' "$absolute_rc" "$bare_rc"
for tool in dirname sed uname timeout gtimeout; do
  rc=0
  PATH="$dir" "$origin" --noprofile --norc -c 'command -v "$1" >/dev/null' probe "$tool" >/dev/null 2>&1 || rc=$?
  printf 'lookup_%s_rc=%d\n' "$tool" "$rc"
done
printf 'execution_checks_v2\n'
entry_kind=absent
for entry in "$dir/bash" "$dir/bash.exe"; do
  if [ -L "$entry" ]; then entry_kind=link; break; fi
  if [ -f "$entry" ]; then entry_kind=file; break; fi
done
printf 'fixture_bash_entry_kind=%s\n' "$entry_kind"
if [ "$bare_rc" -ne 0 ] || [ "$absolute_rc" -ne 0 ]; then
  if [ "$entry_kind" = absent ]; then printf 'fixture_entry_exec_rc=not_run\n'; else
    entry_rc=0; PATH="$dir" "$entry" --noprofile --norc -c 'builtin true' >/dev/null 2>&1 || entry_rc=$?
    printf 'fixture_entry_exec_rc=%d\n' "$entry_rc"
  fi
fi
if [ "$absolute_rc" -ne 0 ]; then
  printf 'original_child_hidden_tools=not_run\n'
  exit 0
fi
hidden_rc=0
PATH="$dir" "$origin" --noprofile --norc -c '
  ! command -v timeout >/dev/null && ! command -v gtimeout >/dev/null
' >/dev/null 2>&1 || hidden_rc=$?
printf 'original_child_hidden_tools_rc=%d\n' "$hidden_rc"
[ "$hidden_rc" -eq 0 ] || exit 0
mkdir "$dir/project" || exit 2
printf 'child_shell_checks_v1\n'
sh_rc=0; sh_marker="$(PATH="$dir" "$origin" -c 'sh -c "printf probe_sh_ok"' 2>/dev/null)" || sh_rc=$?
sh_ok=0; [ "$sh_marker" = probe_sh_ok ] && sh_ok=1
printf 'bare_sh_rc=%d\nbare_sh_marker=%d\n' "$sh_rc" "$sh_ok"
child="$dir/project/env-bash-probe"
printf '%s\n' '#!/usr/bin/env bash' 'printf probe_env_bash_ok' > "$child" || exit 2
chmod +x "$child" || exit 2
env_rc=0; env_marker="$(PATH="$dir" "$origin" -c '"$1"' probe "$child" 2>/dev/null)" || env_rc=$?
env_ok=0; [ "$env_marker" = probe_env_bash_ok ] && env_ok=1
printf 'env_bash_child_rc=%d\nenv_bash_child_marker=%d\n' "$env_rc" "$env_ok"

printf 'dirname_forward_checks_v1\n'
rc=0
out="$(PATH="$dir" "$origin" --noprofile --norc -c '"$1" ./sentinel' probe "$original_dirname" 2>/dev/null)" || rc=$?
ok=0; [ "$out" = "." ] && ok=1
printf 'original_dirname_rc=%d\noriginal_dirname_marker=%d\n' "$rc" "$ok"
setup=0; fixture_forward_tool "$dir" flow_probe_dirname "$original_dirname" || setup=$?
printf 'dirname_shim_setup_rc=%d\n' "$setup"
if [ "$setup" -eq 0 ]; then
  rc=0
  out="$(PATH="$dir" "$origin" --noprofile --norc -c 'flow_probe_dirname ./sentinel' 2>/dev/null)" || rc=$?
  ok=0; [ "$out" = "." ] && ok=1
  printf 'dirname_shim_rc=%d\ndirname_shim_marker=%d\n' "$rc" "$ok"
fi
dir_rc=0
dot="$(PATH="$dir" "$origin" --noprofile --norc -c 'dirname ./sentinel' 2>/dev/null)" || dir_rc=$?
dot_ok=0; [ "$dot" = "." ] && dot_ok=1
printf 'dirname_execution_rc=%d\ndirname_expected_output=%d\n' "$dir_rc" "$dot_ok"
[ "$dir_rc" -eq 0 ] && [ "$dot_ok" -eq 1 ] || exit 0
test "$#" -eq 1 && test -f "$1" || { printf 'doctor_rc=not_run\n'; exit 0; }
if PATH="$dir" command -v timeout >/dev/null 2>&1 || PATH="$dir" command -v gtimeout >/dev/null 2>&1; then
  printf 'doctor_rc=not_run_hidden_tools_resolved\n'
  exit 0
fi
proj="$dir/project"
test -d "$proj" || exit 2
doctor_rc=0
doctor_output="$(HOME="$proj" FLOW_GLOBAL_KB="$proj" FLOW_PROJECT_ROOT="$proj" PATH="$dir" "$origin" "$1" doctor 2>&1)" || doctor_rc=$?
match=0
while IFS= read -r line; do
  case "$line" in *"timeout:   partial"*) match=1 ;; esac
done <<< "$doctor_output"
printf 'doctor_rc=%d\ndoctor_timeout_partial=%d\n' "$doctor_rc" "$match"
