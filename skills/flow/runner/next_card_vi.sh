# next_card_vi.sh — Opt-in Vietnamese cold-start & session-switch Next-Card brief
# Sourced by skills/flow/runner/flow.sh (optional-soft: deleting this file or setting
# FLOW_NEXT_CARD=0 / FLOW_NEXT_CARD_DISABLE=1 cleanly restores baseline status/resume).
# Strictly read-only: acquires no lock, mutates no tracked/plan/receipt state, spawns no
# daemon/server/DB, and terminates when flow.sh returns (ADR 0001 process-token invariant).
# Bash 3.2 + Git Bash portable.

_vi_next_card_enabled() {
  case "${FLOW_NEXT_CARD_DISABLE:-0}" in
    1|true|TRUE|yes|YES) return 1 ;;
  esac
  case "${FLOW_NEXT_CARD:-1}" in
    0|false|FALSE|off|OFF|no|NO) return 1 ;;
  esac
  return 0
}

_vi_mode_value() {
  local m=""
  if [ -f "$MODE_FILE" ]; then
    m="$(tr -d '\r\n' < "$MODE_FILE" 2>/dev/null | awk 'NF{print; exit}')"
  fi
  printf '%s' "${m:-teach}"
}

_vi_pid_alive() { # $1 = numeric pid on same host -> 0 if alive, 1 if dead
  local p="${1:-}"
  case "$p" in ''|*[!0-9]*) return 1 ;; esac
  [ "$p" -gt 0 ] 2>/dev/null || return 1
  if kill -0 "$p" 2>/dev/null; then return 0; fi
  if [ -d "/proc" ]; then
    [ -d "/proc/$p" ] && return 0
    return 1
  fi
  ps -p "$p" >/dev/null 2>&1 && return 0
  return 1
}

_vi_one_line_clean() { # $1 text, $2 max chars (default 200) — redacts BEFORE UTF-8 codepoint truncation
  local max="${2:-200}" cleaned py
  cleaned="$(printf '%s\n' "${1:-}" | _redact_secrets | tr '\r\n\t' '   ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//')"
  [ -n "$cleaned" ] || return 0
  py="$(_python 2>/dev/null || true)"
  if [ -n "$py" ]; then
    "$py" -c 'import sys
s = sys.stdin.buffer.read().decode("utf-8", "replace").rstrip("\r\n")
n = int(sys.argv[1])
sys.stdout.buffer.write(s[:n].encode("utf-8"))' "$max" <<EOF
$cleaned
EOF
  else
    printf '%s' "$cleaned" | awk -v m="$max" '{ print substr($0, 1, m) }'
  fi
}

_vi_done_def_short() { # $1 project type
  case "${1:-web}" in
    web)
      printf '%s' "URL web triển khai chạy thật (không tính localhost/example.com) + output kiểm tra HTTP/curl thực tế kèm exit 0 (test xanh không thay được bằng chứng chạy thật)"
      ;;
    cli)
      printf '%s' "cài đặt và chạy lệnh CLI thật trả về đúng output mong đợi kèm exit 0 (test xanh không thay được bằng chứng chạy thật)"
      ;;
    library)
      printf '%s' "import được API công khai + chạy ví dụ sử dụng thật + đạt ngưỡng coverage"
      ;;
    skill)
      printf '%s' "cài vào thư mục skills của host và chạy phiên thực tế đạt tiêu chí hoàn tất"
      ;;
    *)
      printf '%s' "bằng chứng chạy thật ngoài thực tế phù hợp loại dự án (test xanh không thay được bằng chứng chạy thật)"
      ;;
  esac
}

_vi_detect_brownfield_markers() {
  # Inspect $ROOT read-only for existing non-Flow code surfaces.
  local markers="" count=0 candidate label
  for candidate in \
    "package.json" "index.html" "vite.config.ts" "vite.config.js" \
    "next.config.mjs" "next.config.js" "astro.config.mjs" \
    "pyproject.toml" "requirements.txt" "Cargo.toml" "go.mod" \
    "server.js" "app.py" "main.py" "src" "app" "pages" "public"; do
    if [ -f "$ROOT/$candidate" ]; then
      label="$candidate"
    elif [ -d "$ROOT/$candidate" ]; then
      label="${candidate}/"
    else
      continue
    fi
    count=$((count + 1))
    if [ "$count" -le 6 ]; then
      if [ -z "$markers" ]; then markers="$label"; else markers="$markers, $label"; fi
    fi
  done
  [ -n "$markers" ] || return 1

  local detail="" pkg_name="" html_title="" src_files=""
  if [ -f "$ROOT/package.json" ]; then
    pkg_name="$(tr -d '\r' < "$ROOT/package.json" 2>/dev/null | sed -nE 's/.*"name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' | head -1)"
    pkg_name="$(_vi_one_line_clean "$pkg_name" 60)"
    [ -n "$pkg_name" ] && detail="gói '$pkg_name'"
  fi
  if [ -f "$ROOT/index.html" ]; then
    html_title="$(tr -d '\r' < "$ROOT/index.html" 2>/dev/null | sed -nE 's/.*<[Tt][Ii][Tt][Ll][Ee][^>]*>([^<]+)<\/[Tt][Ii][Tt][Ll][Ee]>.*/\1/p' | head -1)"
    html_title="$(_vi_one_line_clean "$html_title" 60)"
    if [ -n "$html_title" ]; then
      [ -n "$detail" ] && detail="$detail, "
      detail="${detail}trang '$html_title'"
    fi
  fi
  if [ -d "$ROOT/src" ]; then
    src_files="$(ls "$ROOT/src" 2>/dev/null | head -4 | tr '\n' ',' | sed -E 's/,$//; s/,/, /g')"
    src_files="$(_vi_one_line_clean "$src_files" 80)"
    if [ -n "$src_files" ]; then
      [ -n "$detail" ] && detail="$detail, "
      detail="${detail}src: $src_files"
    fi
  fi
  if [ -n "$detail" ]; then
    printf '%s (%s)' "$markers" "$detail"
  else
    printf '%s' "$markers"
  fi
  return 0
}

_vi_format_path_list() { # stdin: newline-separated paths -> echoes "count|p1, p2, p3, p4 (+N tệp)"
  awk '
    NF {
      n++
      if (n <= 4) {
        if (list == "") list = $0
        else list = list ", " $0
      }
    }
    END {
      if (n > 4) list = list " (+" (n - 4) " tệp)"
      printf "%d|%s\n", n + 0, list
    }
  '
}

_vi_web_changes_summary() (
  # Passive read-only summary of recent/uncommitted web/project changes.
  # Zero index lock writes, zero filter execution, Bash 3.2 portable.
  local _ATT_GIT_READ_ONLY=1
  _att_strip_git_env
  export GIT_OPTIONAL_LOCKS=0 GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0
  local out="" dirty_raw="" dirty_fmt="" dirty_n=0 dirty_list=""
  local head_oid="" commit_info="" cfiles_raw="" cfiles_fmt="" cfiles_n=0 cfiles_list=""
  local passive_ok=1

  if _att_git_ok 2>/dev/null; then
    if _att_git_passive_config 2>/dev/null; then
      dirty_raw="$(_att_git -c core.quotepath=false status --porcelain=v1 --untracked-files=all 2>/dev/null | tr -d '\r' | awk '
        length($0) >= 4 {
          xy = substr($0, 1, 2)
          p = substr($0, 4)
          gsub(/^"|"$/, "", p)
          if (xy ~ /R/ && index(p, " -> ") > 0) sub(/.* -> /, "", p)
          gsub(/^"|"$/, "", p)
          if (p == ".flow" || p ~ /^\.flow\// || p ~ /^flow\/\.lock/ || p == "cards/.inflight") next
          if (p != "") print p
        }
      ' || true)"
      if [ -n "$dirty_raw" ]; then
        dirty_fmt="$(printf '%s\n' "$dirty_raw" | _vi_format_path_list)"
        IFS='|' read -r dirty_n dirty_list <<EOF
$dirty_fmt
EOF
      fi
    else
      passive_ok=0
    fi

    head_oid="$(_att_full_commit HEAD 2>/dev/null || true)"
    if [ -n "$head_oid" ]; then
      commit_info="$(_att_git log -n 1 --format='%h (%s)' 2>/dev/null | tr -d '\r' | head -1 || true)"
      commit_info="$(_vi_one_line_clean "$commit_info" 85)"
      cfiles_raw="$(_att_git -c core.quotepath=false diff-tree --no-commit-id --name-only -r --root HEAD 2>/dev/null | tr -d '\r' | awk '
        $0 != "" && $0 != ".flow" && $0 !~ /^\.flow\// { print }
      ' || true)"
      if [ -n "$cfiles_raw" ]; then
        cfiles_fmt="$(printf '%s\n' "$cfiles_raw" | _vi_format_path_list)"
        IFS='|' read -r cfiles_n cfiles_list <<EOF
$cfiles_fmt
EOF
      fi
    fi

    if [ "$dirty_n" -gt 0 ] && [ -n "$commit_info" ]; then
      out="Chưa commit (${dirty_n} tệp): ${dirty_list}; commit gần nhất ${commit_info}${cfiles_list:+ [${cfiles_list}]}"
    elif [ "$dirty_n" -gt 0 ]; then
      out="Chưa commit (${dirty_n} tệp, chưa có commit HEAD): ${dirty_list}"
    elif [ -n "$commit_info" ]; then
      if [ "$passive_ok" -eq 0 ]; then
        out="Commit gần nhất ${commit_info}${cfiles_list:+ (${cfiles_list})}; bỏ qua git status vì cấu hình filter không thụ động"
      else
        out="Commit gần nhất ${commit_info}${cfiles_list:+ — đổi ${cfiles_n} tệp: ${cfiles_list}} (cây Git sạch)"
      fi
    fi
  fi

  if [ -z "$out" ]; then
    local bf="" flow_parts=""
    bf="$(_vi_detect_brownfield_markers 2>/dev/null || true)"
    [ -d "$FLOW_DIR" ] && [ ! -L "$FLOW_DIR" ] && flow_parts="flow/"
    if [ -d "$CARDS_DIR" ] && [ ! -L "$CARDS_DIR" ]; then
      if [ -z "$flow_parts" ]; then flow_parts="cards/"; else flow_parts="$flow_parts, cards/"; fi
    fi
    if [ -n "$bf" ]; then
      out="Mã nguồn/web hiện có trên đĩa (ngoài Git): ${bf}${flow_parts:+; kèm $flow_parts}"
    elif [ -n "$flow_parts" ]; then
      out="Chưa có tệp web/mã nguồn đổi trên đĩa (ngoài Git); hiện có tài liệu Flow: ${flow_parts}"
    else
      out="Chưa có tệp web/mã nguồn nào thay đổi (thư mục dự án mới)"
    fi
  fi

  _vi_one_line_clean "$out" 220
)

_vi_first_open_decision() { # optional $1 specific stage file; else scan 02/03/05 (spaced-path safe)
  local target="${1:-}" f body line
  if [ -n "$target" ]; then
    [ -f "$target" ] || return 1
    set -- "$target"
  else
    set -- "$FLOW_DIR/02-scope.md" "$FLOW_DIR/03-prd.md" "$FLOW_DIR/05-contract.md"
  fi
  for f in "$@"; do
    [ -f "$f" ] || continue
    body="$(_heading_slice "$f" "Open decisions" 2>/dev/null || true)"
    [ -n "$body" ] || continue
    line="$(printf '%s\n' "$body" | grep -m1 -E '^[[:space:]]*- \[ \]' | sed -E 's/^[[:space:]]*- \[ \][[:space:]]*//' || true)"
    if [ -n "$line" ]; then
      printf '%s: %s' "$(basename "$f")" "$(_vi_one_line_clean "$line" 180)"
      return 0
    fi
  done
  return 1
}

_vi_auto_state_probe() (
  # Subshell keeps _ATT_GIT_READ_ONLY and _ATT_A_* isolated from caller.
  local st="INACTIVE" enf=0
  local _ATT_GIT_READ_ONLY=1
  _att_strip_git_env
  export GIT_OPTIONAL_LOCKS=0 GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0
  st="$(_att_auto_state_read 2>/dev/null || echo INACTIVE)"
  st="$(printf '%s' "$st" | tr -d '\r\n')"
  [ -n "$st" ] || st="INACTIVE"
  if _att_auto_is_enforcing 2>/dev/null; then
    enf=1
  fi
  printf '%s|%s\n' "$st" "$enf"
)

_vi_stage_receipt_probe() (
  # Subshell keeps _ATT_GIT_READ_ONLY and _ATT_R_* isolated from caller.
  local stage="$1" rp st="missing"
  local _ATT_GIT_READ_ONLY=1
  _att_strip_git_env
  export GIT_OPTIONAL_LOCKS=0 GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0
  if ! _att_git_ok 2>/dev/null || ! _att_is_stage "$stage" 2>/dev/null; then
    printf 'n/a'
    return 0
  fi
  rp="$(_att_receipt_path semantic_gate stage "$stage" 2>/dev/null || true)"
  if [ -z "$rp" ] || [ ! -e "$rp" ]; then
    printf 'missing'
    return 0
  fi
  st="$(_att_receipt_status "$rp" semantic_gate stage "$stage" 2>/dev/null || true)"
  st="$(printf '%s' "$st" | tr -d '\r\n')"
  printf '%s' "${st:-missing}"
)

_vi_card_receipt_probe() (
  # Prints: sem_status|sem_verdict|sem_survived_oos|live_status|stage05_status|git_clean_state|head_short
  local cid="$1" sp lp ap rp05 head="" sem_st="missing" sem_verd="none" sem_rev="" sem_oos=0 live_st="missing" st05="missing" wt="nongit"
  local _ATT_GIT_READ_ONLY=1
  _att_strip_git_env
  export GIT_OPTIONAL_LOCKS=0 GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0
  if _att_git_ok 2>/dev/null; then
    head="$(_att_full_commit HEAD 2>/dev/null || true)"
    if ! _att_git_passive_config 2>/dev/null; then
      wt="unsupported"
    elif _att_git_clean_for_attest 2>/dev/null; then
      wt="clean"
    else
      wt="dirty"
    fi
    if [ -f "$FLOW_DIR/05-contract.md" ]; then
      rp05="$(_att_receipt_path semantic_gate stage "05-contract" 2>/dev/null || true)"
      if [ -n "$rp05" ] && [ -e "$rp05" ]; then
        st05="$(_att_receipt_status "$rp05" semantic_gate stage "05-contract" 2>/dev/null || true)"
        st05="$(printf '%s' "$st05" | tr -d '\r\n')"
        [ -n "$st05" ] || st05="missing"
      fi
    fi
    sp="$(_att_receipt_path semantic_gate card "$cid" 2>/dev/null || true)"
    if [ -n "$sp" ] && { [ -e "$sp" ] || [ -L "$sp" ]; }; then
      _ATT_R_subject_revision=""
      _ATT_R_verdict=""
      if _att_receipt_status "$sp" semantic_gate card "$cid" >/dev/null 2>&1; then
        sem_st="current"
        sem_verd="${_ATT_R_verdict:-pass}"
        sem_rev="${_ATT_R_subject_revision:-}"
        if [ -n "$sem_rev" ] && [ -n "$head" ] && [ "$sem_rev" != "$head" ]; then
          sem_oos=1
        fi
      else
        sem_st="$(_att_receipt_status "$sp" semantic_gate card "$cid" 2>/dev/null || true)"
        sem_st="$(printf '%s' "$sem_st" | tr -d '\r\n')"
        [ -n "$sem_st" ] || sem_st="invalid"
      fi
    fi
    ap="$(_att_attempt_path "$cid" 2>/dev/null || true)"
    lp="$(_att_receipt_path live_verify card "$cid" 2>/dev/null || true)"
    if [ -n "$ap" ] && { [ -e "$ap" ] || [ -L "$ap" ]; }; then
      live_st="interrupted"
    elif [ -n "$lp" ] && { [ -e "$lp" ] || [ -L "$lp" ]; }; then
      if _att_receipt_status "$lp" live_verify card "$cid" >/dev/null 2>&1; then
        live_st="current"
      else
        live_st="$(_att_receipt_status "$lp" live_verify card "$cid" 2>/dev/null || true)"
        live_st="$(printf '%s' "$live_st" | tr -d '\r\n')"
        [ -n "$live_st" ] || live_st="invalid"
      fi
    fi
  fi
  local hshort=""
  [ -n "$head" ] && hshort="$(printf '%s' "$head" | cut -c1-7)"
  printf '%s|%s|%s|%s|%s|%s|%s\n' "$sem_st" "$sem_verd" "$sem_oos" "$live_st" "$st05" "$wt" "$hshort"
)

_vi_pick_focus_card() { # echoes canonical C-NNN or empty
  [ ! -L "$CARDS_DIR" ] || return 0
  local infl id ts f num best_done="" anomaly_done="" ptype ev host probe sem_st live_st auto_probe auto_st auto_enf
  ptype="$(get_project_type)"
  auto_probe="$(_vi_auto_state_probe)"
  IFS='|' read -r auto_st auto_enf <<EOF
$auto_probe
EOF
  infl="$(_inflight_file)"
  if [ -f "$infl" ]; then
    while read -r id ts; do
      [ -n "$id" ] || continue
      f="$(resolve_card_file "$id" 2>/dev/null || true)"
      [ -n "$f" ] && [ -f "$f" ] && [ ! -L "$f" ] || continue
      if [ "$(card_status "$f")" != "done" ]; then
        printf '%s' "$(basename "$f" .md)"
        return 0
      fi
    done < "$infl"
  fi
  for f in "$CARDS_DIR"/C-*.md; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    id="$(basename "$f" .md)"
    num="${id#C-}"
    case "$num" in ""|*[!0-9]*) continue ;; esac
    [ "${#num}" -ge 3 ] || continue
    if [ "$(card_status "$f")" != "done" ]; then
      printf '%s' "$id"
      return 0
    fi
    best_done="$id"
    if [ -z "$anomaly_done" ]; then
      if ! _card_done_evidence_ok "$f"; then
        anomaly_done="$id"
      elif [ "$ptype" = "web" ]; then
        ev="$(_evidence_body "$f")"
        host="$(_evidence_url_host "$ev")"
        if ! _evidence_url_host_ok "$host"; then
          anomaly_done="$id"
        fi
      fi
      if [ -z "$anomaly_done" ]; then
        probe="$(_vi_card_receipt_probe "$id")"
        IFS='|' read -r sem_st _ _ live_st _ _ _ <<EOF
$probe
EOF
        case "$sem_st" in
          stale|red|invalid) anomaly_done="$id" ;;
          missing) [ "$auto_enf" = "1" ] && anomaly_done="$id" ;;
        esac
        if [ -z "$anomaly_done" ]; then
          case "$live_st" in
            interrupted|red|invalid|stale) anomaly_done="$id" ;;
            missing) [ "$auto_enf" = "1" ] && anomaly_done="$id" ;;
          esac
        fi
      fi
    fi
  done
  if [ -n "$anomaly_done" ]; then
    printf '%s' "$anomaly_done"
    return 0
  fi
  [ -n "$best_done" ] && printf '%s' "$best_done"
  return 0
}

_emit_vi_next_card() { # $1 = status|resume, $2 = explicit C-NNN or ""
  local caller="${1:-status}" explicit_card="${2:-}"
  local idx mode_val ptype auto_probe auto_st auto_enf done_short na nv plan_ok=0 focus_cid=""
  idx="$(current_stage_idx)"
  mode_val="$(_vi_mode_value)"
  ptype="$(get_project_type)"
  auto_probe="$(_vi_auto_state_probe)"
  IFS='|' read -r auto_st auto_enf <<EOF
$auto_probe
EOF
  done_short="$(_vi_done_def_short "$ptype")"
  na="$(_next_action)"
  nv="$(_next_verb_from "$na")"
  if [ "$idx" -ge "$LAST_STAGE_IDX" ] && planning_complete; then
    plan_ok=1
  fi
  if [ -n "$explicit_card" ]; then
    focus_cid="$explicit_card"
  elif [ "$plan_ok" -eq 1 ] && [ ! -L "$CARDS_DIR" ] && [ "$(highest_card)" -gt 0 ]; then
    focus_cid="$(_vi_pick_focus_card)"
  fi

  {
    echo "flow ${caller} (tóm tắt tiếng Việt — chỉ đọc, không tự chạy lệnh ghi)"
    echo "  project: $ROOT"
    echo "  mode:    $mode_val | type: $ptype | auto: $auto_st"

    # Foreign / live background lock check (advisory STOP; never blocks read-only status/resume).
    # Distinguishes genuinely held locks from residual flow/.lock files left by already-exited commands:
    #   1) Same host + numeric LOCK_PID: _vi_pid_alive is ground truth (matches flow.sh dead-PID reclaim).
    #      Dead PID => prior command already finished (not held). Live PID (!= $$) => genuinely running
    #      right now (including active background ppid:* jobs), unless owned by our own strong sid:/tty:/*.
    #   2) Cross-host or empty LOCK_PID: trust strong foreign sid:/tty:/* within TTL (even when this
    #      read-only probe runs headless without TTY/SID), while ignoring weak residual ppid:* locks.
    #   3) Fresh mid-claim (flow/.lock.claim or flow/.lock.d without flow/.lock, mtime <= TTL): STOP.
    local me myhost lock_active=0 lock_age=0
    me="$(flow_lock_owner)"
    myhost="$(uname -n 2>/dev/null || echo host)"
    if _read_lock && [ -n "$LOCK_OWNER" ]; then
      lock_age=$(( $(_now) - LOCK_TS ))
      [ "$lock_age" -lt 0 ] && lock_age=0
      if [ "$lock_age" -lt "$FLOW_LOCK_TTL" ]; then
        if [ "$LOCK_HOST" = "$myhost" ] && [ -n "$LOCK_PID" ]; then
          if [ "$LOCK_PID" != "$$" ] && _vi_pid_alive "$LOCK_PID"; then
            if ! { flow_owner_strong "$me" && [ "$LOCK_OWNER" = "$me" ]; }; then
              lock_active=1
            fi
          fi
        else
          if flow_owner_strong "$LOCK_OWNER" && [ "$LOCK_OWNER" != "$me" ]; then
            lock_active=1
          fi
        fi
      fi
    elif [ -f "$LOCK_CLAIM" ] || [ -d "$LOCK_DIR" ]; then
      local ttl_min claim_target
      ttl_min=$(( (FLOW_LOCK_TTL + 59) / 60 ))
      claim_target="$LOCK_DIR"
      [ -d "$claim_target" ] || claim_target="$LOCK_CLAIM"
      if ! find "$claim_target" -maxdepth 0 -mmin +"$ttl_min" 2>/dev/null | grep -q .; then
        lock_active=1
        LOCK_OWNER="mid-claim"
        LOCK_CMD="claiming"
        lock_age=0
      fi
    fi

    local summary_vi="" question_vi="Không (đã đủ thông tin trong repo để hướng dẫn bước kế)."
    local web_changed_vi="" next_step_vi="" who_acts_vi="" why_vi="" missing_ev_vi=""
    local who_open_vi="Bạn chốt 1 quyết định mở ở trên và xác nhận; ngay sau đó AI thực hiện đúng bước tiếp theo trong phạm vi cho phép (không hỏi lại, không vượt scope)."
    local who_ready_vi="Bạn xác nhận thực hiện; ngay sau đó AI làm đúng bước tiếp theo trong phạm vi Allowed files / cổng hiện tại (không hỏi lại, không vượt scope)."
    web_changed_vi="$(_vi_web_changes_summary)"

    if [ "$lock_active" -eq 1 ]; then
      summary_vi="Phát hiện phiên khác [$LOCK_OWNER] vừa thao tác ${lock_age}s trước (lệnh '${LOCK_CMD:-?}')."
      question_vi="Không — không tự cưỡng bức mở khóa khi phiên kia còn đang hoạt động."
      next_step_vi="DỪNG (STOP) lệnh ghi và chờ/đóng phiên đang giữ khóa (chỉ chạy 'flow.sh unlock' nếu chắc chắn phiên kia đã tắt hẳn; tuyệt đối không dùng FLOW_FORCE)."
      who_acts_vi="Bạn kiểm tra/đóng phiên đang giữ khóa flow/.lock; AI dừng mọi thao tác ghi (không dùng FLOW_FORCE)."
      why_vi="Hai phiên cùng sửa thư mục flow/ sẽ làm hỏng trạng thái kế hoạch và cổng kiểm chứng."
      missing_ev_vi="Khóa flow/.lock được giải phóng an toàn trước khi chạy lệnh chuyển bước tiếp theo."
    elif [ -n "$focus_cid" ]; then
      local cid="$focus_cid"
      local cfile="$CARDS_DIR/$cid.md"
      local cst ctitle cscope callowed verify_raw v_total v_done v_first infl_file is_inflight=0 plan_prefix
      cst="$(card_status "$cfile")"
      ctitle="$(grep -m1 -E '^#[[:space:]]' "$cfile" 2>/dev/null | tr -d '\r' | sed -E -e 's/^#[[:space:]]*[Cc]-[0-9]+//' -e 's/^[[:space:]]+//' -e 's/^(-|:|—)[[:space:]]*//' -e 's/[[:space:]]*$//')"
      ctitle="$(_vi_one_line_clean "${ctitle:-$cid}" 120)"
      cscope="$(_heading_slice "$cfile" "Scope" 2>/dev/null | awk 'NF{print}' | head -2)"
      cscope="$(_vi_one_line_clean "$cscope" 180)"
      callowed="$(_heading_slice "$cfile" "Allowed files" 2>/dev/null | awk 'NF{print}' | head -2)"
      callowed="$(_vi_one_line_clean "$callowed" 140)"
      verify_raw="$(_heading_slice "$cfile" "Verify" 2>/dev/null)"
      v_total="$(printf '%s\n' "$verify_raw" | grep -cE '^[[:space:]]*- \[[ xX]\]' || true)"
      v_done="$(printf '%s\n' "$verify_raw" | grep -cE '^[[:space:]]*- \[[xX]\]' || true)"
      v_first="$(printf '%s\n' "$verify_raw" | grep -m1 -E '^[[:space:]]*- \[ \]' | sed -E 's/^[[:space:]]*- \[ \][[:space:]]*//' || true)"
      [ -n "$v_first" ] || v_first="$(printf '%s\n' "$verify_raw" | grep -m1 -E '^[[:space:]]*- \[[xX]\]' | sed -E 's/^[[:space:]]*- \[[xX]\][[:space:]]*//' || true)"
      v_first="$(_vi_one_line_clean "$v_first" 120)"
      infl_file="$(_inflight_file)"
      if [ -f "$infl_file" ] && grep -q "^$cid " "$infl_file" 2>/dev/null && [ "$cst" != "done" ]; then
        is_inflight=1
      fi
      if [ "$plan_ok" -eq 1 ]; then
        plan_prefix="Kế hoạch 00..05 đã PASS"
      else
        plan_prefix="Kế hoạch 00..05 CHƯA hoàn tất sạch (đang xem riêng thẻ $cid)"
      fi

      local ev ev_empty=0 ev_score=0 ev_host="" has_live_url=0 green_test_only=0 card_fills=""
      ev="$(_evidence_body "$cfile")"
      _evidence_is_empty "$ev" && ev_empty=1
      if [ "$ev_empty" -eq 0 ]; then
        ev_score="$(_evidence_signal_score "$ev" "$ROOT")"
        ev_host="$(_evidence_url_host "$ev")"
        _evidence_url_host_ok "$ev_host" && has_live_url=1
        if [ "$ptype" = "web" ] && [ "$has_live_url" -eq 0 ]; then
          green_test_only=1
        fi
      fi
      card_fills="$(grep -n '\[FILL' "$cfile" 2>/dev/null | head -1 | cut -d: -f1 || true)"

      local rprobe sem_st sem_verd sem_oos live_st st05 wt_state head_short
      rprobe="$(_vi_card_receipt_probe "$cid")"
      IFS='|' read -r sem_st sem_verd sem_oos live_st st05 wt_state head_short <<EOF
$rprobe
EOF

      local od_left=""
      od_left="$(_vi_first_open_decision || true)"
      if [ -n "$od_left" ]; then
        question_vi="$od_left"
        who_acts_vi="$who_open_vi"
      else
        question_vi="Không (phạm vi, hợp đồng kỹ thuật và trạng thái thẻ đã có sẵn trong repo; không cần transcript phiên cũ)."
        who_acts_vi="$who_ready_vi"
      fi

      local st_label="${cst:-unknown}"
      [ "$is_inflight" -eq 1 ] && st_label="${st_label} (đang làm dở / in-flight)"
      local sem_note="$sem_st"
      if [ "$sem_st" = "current" ]; then
        if [ "$sem_oos" = "1" ]; then
          sem_note="current ($sem_verd, HỢP LỆ — giữ nguyên hiệu lực qua commit mới ngoài phạm vi card, KHÔNG bị stale)"
        else
          sem_note="current ($sem_verd)"
        fi
      fi

      echo "  card:    $cid — $ctitle [status: $st_label]"
      [ -n "$cscope" ] && echo "  scope:   $cscope"
      [ -n "$callowed" ] && echo "  files:   $callowed"
      echo "  verify:  ${v_done}/${v_total} mục đã tích${v_first:+ (lệnh: $v_first)} | evidence_score: ${ev_score}/2$([ "$green_test_only" -eq 1 ] && printf ' [THIẾU URL WEB CHẠY THẬT — mới có log test/local]' || true)"
      echo "  receipt: stage_05_semantic=$st05 | card_semantic=$sem_note | card_live_verify=$live_st | git=$wt_state${head_short:+@$head_short}"

      if [ "$cst" != "done" ]; then
        if [ "$live_st" = "red" ]; then
          summary_vi="$plan_prefix; KIỂM TRA THẤT BẠI: thẻ $cid ($ctitle, status: $st_label) có biên nhận live_verify='red' — đã chạy kiểm chứng thực tế nhưng kết quả thất bại/fail (semantic=$sem_st)."
          next_step_vi="CHƯA ĐƯỢC chốt 'done' cho $cid; sửa lỗi khiến kiểm chứng chạy thật thất bại, chạy lại ## Verify rồi ký lại 'flow.sh attest live-verify $cid ...' và cập nhật ## Evidence trước khi chạy 'flow.sh card done $cid' (chờ người dùng xác nhận)."
          why_vi="Trạng thái hiện tại là KIỂM TRA THẤT BẠI (live_verify='red' — đã chạy kiểm chứng thực tế nhưng fail, không phải chưa kiểm và không phải bản cũ)."
          missing_ev_vi="Bản sửa lỗi + kết quả chạy thật đạt pass và biên nhận live_verify trạng thái current tại HEAD sạch ($done_short)."
        elif [ "$sem_st" = "red" ]; then
          summary_vi="$plan_prefix; KIỂM TRA THẤT BẠI: thẻ $cid ($ctitle, status: $st_label) có biên nhận card_semantic=red — kiểm tra ngữ nghĩa đã chạy nhưng kết quả fail (live_verify=$live_st)."
          next_step_vi="CHƯA ĐƯỢC chốt 'done' cho $cid; khắc phục các lỗi từ kiểm tra ngữ nghĩa trong phạm vi Allowed files (${callowed:-xem cards/$cid.md}), chạy lại 'flow.sh attest semantic --card $cid ...' rồi hoàn tất kiểm chứng thực tế (chờ người dùng xác nhận)."
          why_vi="Trạng thái hiện tại là KIỂM TRA THẤT BẠI (card_semantic=red — kiểm tra ngữ nghĩa đã chạy và chấm fail, không phải chưa kiểm và không phải bản cũ)."
          missing_ev_vi="Bản sửa đáp ứng kiểm tra ngữ nghĩa + biên nhận semantic_gate đạt current (pass) cùng bằng chứng chạy thật ($done_short)."
        elif [ "$live_st" = "interrupted" ]; then
          summary_vi="$plan_prefix; thẻ $cid ($ctitle, status: $st_label) có phiên kiểm chứng live_verify bị ngắt giữa chừng (interrupted — còn dấu attempt chưa thu hồi)."
          next_step_vi="Kiểm tra tiến trình kiểm chứng dở rồi chạy 'flow.sh attest recover $cid' trước khi tiếp tục $cid (chờ người dùng xác nhận)."
          why_vi="Phiên kiểm chứng live_verify bị ngắt giữa chừng nên cần thu hồi dấu attempt dở trước khi tiếp tục."
          missing_ev_vi="Thu hồi attempt dở và bổ sung bằng chứng chạy thật đạt pass ($done_short)."
        elif [ "$live_st" = "invalid" ] || [ "$sem_st" = "invalid" ]; then
          summary_vi="$plan_prefix; thẻ $cid ($ctitle, status: $st_label) có tệp biên nhận hỏng/sai định dạng (card_semantic='$sem_st', live_verify='$live_st')."
          next_step_vi="Kiểm tra tệp biên nhận hỏng của $cid trong .flow/attestations/ rồi hoàn thiện thẻ và ký lại biên nhận hợp lệ (chờ người dùng xác nhận)."
          why_vi="Tệp biên nhận flow-attestation/v1 bị hỏng/sai lược đồ (invalid) nên không thể dùng làm bằng chứng."
          missing_ev_vi="Biên nhận hợp lệ và bằng chứng chạy thật trong cards/$cid.md ($done_short)."
        elif [ "$sem_st" = "stale" ] || [ "$live_st" = "stale" ]; then
          summary_vi="$plan_prefix; BẰNG CHỨNG BẢN CŨ: thẻ $cid ($ctitle, status: $st_label) còn biên nhận từ bản commit/hợp đồng trước (card_semantic=$sem_st, live_verify=$live_st), chưa được kiểm lại trên HEAD hiện tại."
          next_step_vi="Hoàn thiện thẻ $cid trong Allowed files (${callowed:-xem cards/$cid.md}), chạy lại kiểm chứng trên HEAD hiện tại và cập nhật ## Evidence + ký lại biên nhận mới thay cho bản cũ (chờ người dùng xác nhận)."
          why_vi="Trạng thái là BẰNG CHỨNG BẢN CŨ: mã nguồn/commit đã thay đổi sau lần kiểm trước nên biên nhận cũ không còn khớp HEAD hiện tại."
          missing_ev_vi="Bằng chứng chạy thật mới trên HEAD hiện tại trong ## Evidence và biên nhận mới thay thế biên nhận bản cũ ($done_short)."
        elif [ "$green_test_only" -eq 1 ]; then
          summary_vi="$plan_prefix; CHƯA KIỂM trên bản chạy thật: thẻ $cid ($ctitle) vẫn ở trạng thái '$cst', mục ## Evidence mới chỉ có log test xanh hoặc máy cục bộ, chưa có URL web triển khai thực tế."
          next_step_vi="CHƯA ĐƯỢC chốt 'done' cho $cid; triển khai/mở bản web chạy thật, kiểm tra HTTP/curl thực tế lấy phản hồi + exit 0, cập nhật ## Evidence trong cards/$cid.md rồi mới chạy 'flow.sh card done $cid' (khi người dùng xác nhận)."
          why_vi="Trạng thái bằng chứng là CHƯA KIỂM ngoài thực tế: dự án loại 'web' bắt buộc có URL chạy thật + phản hồi HTTP/curl; test xanh không thay được bằng chứng chạy thật và chốt xong lúc này là báo xong sai (false-done)."
          missing_ev_vi="CHƯA KIỂM trên bản web chạy thật — trong cards/$cid.md (mục ## Evidence) cần dán URL web triển khai thật (không dùng localhost/example.com) + lệnh & kết quả kiểm tra HTTP/curl thật kèm exit 0${card_fills:+, và xóa [FILL] tại L$card_fills}."
        elif [ -n "$card_fills" ]; then
          summary_vi="$plan_prefix; thẻ $cid ($ctitle) còn ô [FILL] chưa điền tại dòng L$card_fills (status: $st_label, CHƯA KIỂM)."
          next_step_vi="Điền thật các mục [FILL: ...] trong cards/$cid.md (bắt đầu từ L$card_fills, giới hạn trong Allowed files: ${callowed:-chưa khai báo}), sau đó làm và chạy Verify trước khi gọi 'flow.sh check $cid'."
          why_vi="Thẻ việc còn placeholder [FILL] và hiện CHƯA KIỂM nên cổng cơ học sẽ chặn để tránh làm khi phạm vi thẻ chưa rõ."
          missing_ev_vi="CHƯA KIỂM: xóa hết cụm [FILL: ...] trong cards/$cid.md, chạy tích đủ '- [x]' tại ## Verify và dán bằng chứng thực tế vào ## Evidence ($done_short)."
        elif [ "$plan_ok" -ne 1 ]; then
          summary_vi="$plan_prefix; thẻ $cid ($ctitle) đang ở trạng thái '$st_label' nhưng cần hoàn tất cổng kế hoạch đang chặn trước ($na)."
          next_step_vi="Hoàn tất cổng kế hoạch đang chặn trước ('$na') rồi mới tiếp tục thẻ $cid (chờ người dùng xác nhận)."
          why_vi="Các giai đoạn lập kế hoạch 00..05 phải sạch hoàn toàn trước khi thi công và chốt thẻ việc."
          missing_ev_vi="Cổng kế hoạch 00..05 sạch hoàn toàn cùng bằng chứng thực tế (CHƯA KIỂM) cho $cid ($done_short)."
        else
          summary_vi="$plan_prefix; thẻ hiện tại là $cid ($ctitle) ở trạng thái '$st_label' — CHƯA KIỂM bằng chứng chạy thật (Verify: ${v_done}/${v_total}, Allowed files: ${callowed:-xem thẻ})."
          if [ "$is_inflight" -eq 1 ]; then
            next_step_vi="Tiếp tục hoàn thiện thẻ $cid trong phạm vi Allowed files (${callowed:-xem cards/$cid.md}), chạy thật các lệnh ở ## Verify${v_first:+ ($v_first)}, rồi dán bằng chứng chạy thật vào ## Evidence trước khi chạy 'flow.sh card done $cid' (chờ người dùng xác nhận)."
          else
            next_step_vi="Khi người dùng đồng ý bắt đầu, chạy 'flow.sh card start $cid', triển khai trong Allowed files (${callowed:-xem cards/$cid.md}), chạy ## Verify và dán bằng chứng chạy thật vào ## Evidence trước khi chạy 'flow.sh card done $cid'."
          fi
          why_vi="Các cổng lập kế hoạch 00..05 đã sạch; $cid là thẻ việc tiếp theo/đang dở trên repo và hiện ở trạng thái CHƯA KIỂM (chưa có bằng chứng hoàn tất ngoài thực tế)."
          missing_ev_vi="CHƯA KIỂM: tích đủ '- [x]' ở ## Verify (${v_done}/${v_total}) sau khi chạy thật VÀ thay '(empty until done)' ở ## Evidence trong cards/$cid.md bằng >=2 bằng chứng thực tế ($done_short)."
        fi
      else
        # Card has status: done — audit mechanical/world-state integrity AND v1 receipts!
        local handoff_target="verified" done_plan_note=""
        [ "$sem_verd" = "override" ] && handoff_target="override (lưu ý verdict override được '/flow auto' chấp nhận nhưng handoff-evidence trả về 'override', không phải 'verified')"
        [ "$plan_ok" -ne 1 ] && done_plan_note="$plan_prefix; "
        if [ "$ev_empty" -eq 1 ] || [ "$ev_score" -lt 2 ] || [ "$green_test_only" -eq 1 ] || [ "$v_done" -lt "$v_total" ] || [ -n "$card_fills" ]; then
          summary_vi="${done_plan_note}CẢNH BÁO (CHƯA KIỂM đủ bằng chứng thực tế): cards/$cid.md đang ghi 'status: done' nhưng bằng chứng chạy thật chưa đạt chuẩn loại '$ptype' (Verify ${v_done}/${v_total}, score ${ev_score}/2, live_url=$has_live_url)."
          next_step_vi="KHÔNG công nhận $cid đã hoàn tất; bổ sung kiểm chứng chạy thật ngoài thực tế vào ## Evidence (và tích đủ Verify) rồi chạy 'flow.sh check $cid' (chờ người dùng xác nhận)."
          why_vi="Trạng thái hiện tại là CHƯA KIỂM đủ ngoài thực tế: dòng 'status: done' trên giấy hoặc kết quả unit test xanh không đủ làm bằng chứng hoàn tất cho dự án '$ptype' (test xanh không thay được bằng chứng chạy thật)."
          missing_ev_vi="CHƯA KIỂM: bằng chứng thực tế hợp lệ trong cards/$cid.md (## Evidence): $done_short."
        elif [ "$live_st" = "interrupted" ]; then
          summary_vi="${done_plan_note}Thẻ $cid có phiên kiểm chứng live_verify bị ngắt giữa chừng (interrupted — còn dấu attempt chưa thu hồi)."
          next_step_vi="Kiểm tra tiến trình kiểm chứng dở rồi chạy 'flow.sh attest recover $cid' và ký lại 'flow.sh attest live-verify $cid ...' khi người dùng xác nhận."
          why_vi="Phiên kiểm chứng live_verify bị ngắt giữa chừng (interrupted) nên '/flow auto' và bàn giao tự động sẽ chặn để bảo toàn tính toàn vẹn."
          missing_ev_vi="Thu hồi attempt dở và có biên nhận live_verify trạng thái current (pass) tại HEAD hiện tại."
        elif [ "$live_st" = "red" ]; then
          summary_vi="${done_plan_note}KIỂM TRA THẤT BẠI: Thẻ $cid ($ctitle) có biên nhận live_verify='red' — đã chạy kiểm chứng thực tế nhưng kết quả thất bại/fail (semantic=$sem_st, auto=$auto_st)."
          next_step_vi="KHÔNG coi $cid đã kiểm chứng chạy thật thành công; khắc phục lỗi chạy thật rồi ký lại 'flow.sh attest live-verify $cid ...' trên HEAD sạch (chờ người dùng xác nhận)."
          why_vi="Trạng thái là KIỂM TRA THẤT BẠI (live_verify='red'): đã chạy kiểm chứng thực tế nhưng kết quả thất bại/fail trên commit hiện tại (không phải chưa kiểm và không phải bản cũ)."
          missing_ev_vi="Sửa lỗi và có biên nhận live_verify mới đạt trạng thái current (pass) tại HEAD hiện tại (test xanh không thay được bằng chứng chạy thật)."
        elif [ "$sem_st" = "red" ]; then
          summary_vi="${done_plan_note}KIỂM TRA THẤT BẠI: Thẻ $cid ($ctitle) có status: done nhưng biên nhận card_semantic=red — kiểm tra ngữ nghĩa đã chạy và kết quả fail (live_verify='$live_st', auto='$auto_st')."
          next_step_vi="KHÔNG coi $cid đã đạt bàn giao tự động (unverified); khắc phục các điểm fail của kiểm tra ngữ nghĩa trong phạm vi $cid rồi chạy lại 'flow.sh attest semantic --card $cid ...' (chỉ chạy khi người dùng xác nhận)."
          why_vi="Trạng thái là KIỂM TRA THẤT BẠI (card_semantic=red): phiên kiểm tra ngữ nghĩa đã chạy nhưng trả về kết quả fail (không phải chưa kiểm và không phải bản cũ)."
          missing_ev_vi="Bản sửa lỗi ngữ nghĩa và biên nhận semantic_gate mới đạt 'current' (pass) trên commit HEAD sạch hiện tại."
        elif [ "$live_st" = "invalid" ] || [ "$sem_st" = "invalid" ]; then
          summary_vi="${done_plan_note}CẢNH BÁO (BIÊN NHẬN HỎNG): Thẻ $cid ($ctitle) có tệp biên nhận hỏng/sai định dạng (card_semantic='$sem_st', live_verify='$live_st', auto='$auto_st')."
          next_step_vi="KHÔNG coi $cid đã đạt bàn giao tự động; kiểm tra tệp biên nhận bị hỏng trong .flow/attestations/ rồi ký lại biên nhận hợp lệ trên HEAD sạch (chờ người dùng xác nhận)."
          why_vi="Tệp biên nhận flow-attestation/v1 bị hỏng hoặc sai lược đồ (invalid) nên runner từ chối công nhận."
          missing_ev_vi="Biên nhận flow-attestation/v1 hợp lệ đạt trạng thái current (pass) trên commit HEAD sạch hiện tại."
        elif [ "$sem_st" = "stale" ]; then
          summary_vi="${done_plan_note}BẰNG CHỨNG BẢN CŨ: Thẻ $cid ($ctitle) có status: done nhưng biên nhận card_semantic=stale — biên nhận ký ở commit/hợp đồng trước, sau đó file/hợp đồng trong phạm vi thẻ đã đổi (live_verify='$live_st', auto='$auto_st')."
          next_step_vi="KHÔNG coi $cid đã đạt bàn giao tự động (unverified); rà soát lại thay đổi trong phạm vi $cid trên HEAD hiện tại rồi chạy ký lại 'flow.sh attest semantic --card $cid ...' và 'flow.sh attest live-verify $cid ...' (chỉ chạy khi người dùng xác nhận)."
          why_vi="Trạng thái là BẰNG CHỨNG BẢN CŨ (card_semantic=stale): sau thời điểm ký receipt trước đó, file thuộc phạm vi/hợp đồng của $cid (hoặc trạng thái sạch của cây Git: $wt_state) đã đổi nên bằng chứng bản cũ không còn khớp HEAD hiện tại."
          missing_ev_vi="Biên nhận flow-attestation/v1 mới đạt 'current' (pass) cho semantic_gate và live_verify của $cid trên commit HEAD sạch hiện tại (bằng chứng bản cũ hoặc test xanh không thay được kiểm chứng trên commit mới)."
        elif [ "$sem_st" = "current" ] && [ "$sem_oos" = "1" ]; then
          local auto_repair_hint=""
          [ "$auto_enf" = "1" ] && [ "$auto_st" != "ACTIVE" ] && auto_repair_hint=" và làm mới 'flow.sh auto' (hoặc tắt bằng 'flow.sh auto stop' vì auto-state đang $auto_st)"
          if [ "$live_st" = "stale" ]; then
            summary_vi="${done_plan_note}Thẻ $cid ($ctitle, status: done) giữ nguyên biên nhận ngữ nghĩa semantic_gate = current ($sem_verd, KHÔNG bị cũ/stale) sau commit mới ngoài phạm vi card (stage 05-contract semantic=$st05, live_verify=$live_st, auto=$auto_st) — riêng live_verify là BẰNG CHỨNG BẢN CŨ (live_verify=stale: biên nhận chạy thật thuộc commit bản cũ, chưa kiểm lại trên HEAD hiện tại)."
            next_step_vi="KHÔNG cần ký lại semantic_gate cho $cid (vì commit ngoài phạm vi không làm cũ semantic receipt); riêng live_verify đang là BẰNG CHỨNG BẢN CŨ tại HEAD mới — nếu cần chốt bàn giao tự động '/flow auto' (handoff-evidence -> $handoff_target) tại HEAD mới thì chạy lại 'flow.sh attest live-verify $cid ...'${auto_repair_hint}, còn ở chế độ thủ công (auto: INACTIVE) có thể kiểm lại bản chạy thật hoặc sang thẻ kế / 'flow.sh retro' (khi người dùng xác nhận)."
            why_vi="Cơ chế _att_card_paths_survive xác nhận mọi file và hợp đồng thuộc phạm vi $cid không bị đụng tới ở commit mới nên semantic_gate vẫn current ($sem_verd); riêng live_verify trong chuẩn receipt v1 luôn gắn cứng với đúng mã commit HEAD (hiện là 'stale' — BẰNG CHỨNG BẢN CŨ${auto_repair_hint:+, auto=$auto_st})."
            missing_ev_vi="Biên nhận semantic_gate KHÔNG thiếu (đang current/$sem_verd); nếu cần thay BẰNG CHỨNG BẢN CŨ của live_verify bằng biên nhận khớp HEAD mới hoặc chạy '/flow auto' (auto=$auto_st) thì chạy thêm 1 lần kiểm chứng thật 'attest live-verify' tại HEAD${auto_repair_hint:+ kèm auto-state ACTIVE}."
          elif [ "$live_st" = "missing" ] && [ "$auto_enf" = "1" ]; then
            summary_vi="${done_plan_note}Thẻ $cid ($ctitle, status: done) giữ nguyên biên nhận ngữ nghĩa semantic_gate = current ($sem_verd, KHÔNG bị cũ/stale) sau commit mới ngoài phạm vi card, nhưng live_verify đang CHƯA KIỂM (live_verify=missing) trong khi chính sách auto đang cưỡng chế (auto=$auto_st)."
            next_step_vi="KHÔNG cần ký lại semantic_gate cho $cid (vì commit ngoài phạm vi không làm cũ semantic receipt); live_verify hiện CHƯA KIỂM nên để chốt bàn giao tự động '/flow auto' (handoff-evidence -> $handoff_target) tại HEAD hiện tại hãy chạy 'flow.sh attest live-verify $cid ...'${auto_repair_hint} (khi người dùng xác nhận)."
            why_vi="Cơ chế _att_card_paths_survive giữ semantic_gate ở trạng thái current ($sem_verd); còn live_verify hiện CHƯA KIỂM (missing) trong khi chính sách auto ($auto_st) bắt buộc có biên nhận chạy thật khớp HEAD hiện tại."
            missing_ev_vi="Biên nhận semantic_gate KHÔNG thiếu (đang current/$sem_verd); phần còn thiếu là CHƯA KIỂM biên nhận chạy thật 'attest live-verify' tại HEAD hiện tại${auto_repair_hint:+ kèm auto-state ACTIVE}."
          elif [ "$live_st" = "current" ]; then
            if [ "$auto_enf" = "1" ] && [ "$auto_st" != "ACTIVE" ]; then
              summary_vi="${done_plan_note}Thẻ $cid ($ctitle, status: done) giữ nguyên semantic_gate = current ($sem_verd, KHÔNG bị cũ/stale) qua commit ngoài phạm vi và live_verify = current tại HEAD hiện tại, nhưng .flow/auto-state đang ở mức '$auto_st'."
              next_step_vi="KHÔNG cần ký lại semantic_gate hay live_verify cho $cid (cả hai biên nhận đều đang current); chạy 'flow.sh auto' để làm mới về ACTIVE (hoặc 'flow.sh auto stop' để về chế độ thủ công) khi người dùng xác nhận."
              why_vi="Cả semantic_gate (kế thừa hợp lệ qua commit ngoài phạm vi) và live_verify đều đang current tại HEAD hiện tại, nhưng auto-state='$auto_st' vẫn giữ chốt chặn cưỡng chế của '/flow auto'."
              missing_ev_vi="Không thiếu biên nhận của $cid (semantic_gate=current/$sem_verd, live_verify=current); chỉ cần làm mới .flow/auto-state về ACTIVE qua 'flow.sh auto' hoặc tắt tường minh qua 'flow.sh auto stop'."
            else
              summary_vi="${done_plan_note}Thẻ $cid ($ctitle, status: done) giữ nguyên semantic_gate = current ($sem_verd, KHÔNG bị cũ/stale) qua commit ngoài phạm vi và live_verify = current tại HEAD hiện tại (auto=$auto_st; handoff-evidence -> $handoff_target)."
              next_step_vi="KHÔNG cần ký lại semantic_gate hay live_verify cho $cid (cả hai biên nhận đều đã current tại HEAD hiện tại); chuyển sang thẻ tiếp theo hoặc chạy 'flow.sh retro' để đúc kết bài học (khi người dùng xác nhận)."
              why_vi="Cơ chế _att_card_paths_survive giữ semantic_gate ở trạng thái current ($sem_verd) và live_verify đã được kiểm chứng current tại chính commit HEAD hiện tại."
              missing_ev_vi="Không thiếu biên nhận nào cho $cid (cả semantic_gate và live_verify đều đang current tại HEAD); nếu còn thẻ todo thì tiếp tục thẻ kế, nếu xong hết thì ghi đúc kết vào RETRO.md qua '/flow retro'."
            fi
          else
            summary_vi="${done_plan_note}Thẻ $cid ($ctitle, status: done) giữ nguyên biên nhận ngữ nghĩa semantic_gate = current ($sem_verd, KHÔNG bị cũ/stale) sau commit mới ngoài phạm vi card (stage 05-contract semantic=$st05, live_verify=missing — CHƯA KIỂM, auto=$auto_st)."
            next_step_vi="KHÔNG cần ký lại semantic_gate cho $cid (vẫn current/$sem_verd qua commit ngoài phạm vi); ở chế độ thủ công (auto: INACTIVE) có thể chuyển sang thẻ tiếp theo hoặc chạy 'flow.sh retro' để đúc kết bài học (khi người dùng xác nhận)."
            why_vi="Commit mới nằm ngoài phạm vi file và hợp đồng của $cid nên biên nhận semantic_gate giữ nguyên hiệu lực current ($sem_verd) theo quy tắc kế thừa nhánh của receipt v1; riêng live_verify hiện CHƯA KIỂM (chỉ bắt buộc nếu bật '/flow auto')."
            missing_ev_vi="Không thiếu biên nhận semantic_gate cho $cid; live_verify hiện CHƯA KIỂM và chỉ cần bổ sung nếu muốn bật '/flow auto' (hoặc hoàn tất RETRO.md khi đóng vòng)."
          fi
        elif [ "$live_st" = "stale" ]; then
          summary_vi="${done_plan_note}BẰNG CHỨNG BẢN CŨ: Thẻ $cid ($ctitle, status: done) có biên nhận live_verify=stale — biên nhận chạy thật thuộc commit bản cũ, chưa kiểm lại trên HEAD hiện tại (semantic=$sem_note, auto=$auto_st)."
          next_step_vi="KHÔNG coi $cid đã có kiểm chứng chạy thật khớp HEAD mới; chạy kiểm chứng lại trên bản triển khai của HEAD hiện tại rồi ký lại 'flow.sh attest live-verify $cid ...'$([ "$auto_enf" = "1" ] && [ "$sem_st" != "current" ] && printf " (và 'flow.sh attest semantic --card %s ...')" "$cid" || true) (chỉ chạy khi người dùng xác nhận)."
          why_vi="Trạng thái là BẰNG CHỨNG BẢN CŨ (live_verify=stale): biên nhận chạy thật được ký ở commit trước đó và không còn khớp mã commit HEAD hiện tại (git=$wt_state${head_short:+@$head_short})."
          missing_ev_vi="Biên nhận live_verify mới đạt 'current' (pass) tại HEAD hiện tại thay cho bằng chứng bản cũ (test xanh không thay được bằng chứng chạy thật)."
        elif [ "$auto_enf" = "1" ] && { [ "$sem_st" != "current" ] || [ "$live_st" != "current" ]; }; then
          summary_vi="${done_plan_note}CHƯA KIỂM đủ biên nhận bắt buộc: Thẻ $cid có status: done nhưng chính sách auto đang cưỡng chế (auto=$auto_st) mà biên nhận thẻ chưa có đủ current (semantic=$sem_st/$sem_verd, live_verify=$live_st)."
          next_step_vi="Ký bổ sung biên nhận còn thiếu cho $cid ('flow.sh attest semantic --card $cid ...' nếu semantic != current; 'flow.sh attest live-verify $cid ...' nếu live_verify != current; và chạy 'flow.sh auto' hoặc 'flow.sh auto stop' nếu auto=$auto_st != ACTIVE) trên cây Git sạch (chờ người dùng xác nhận)."
          why_vi="Trạng thái là CHƯA KIỂM biên nhận bắt buộc (missing): khi auto-state đang cưỡng chế ($auto_st), Flow bắt buộc cả semantic_gate (pass|override) và live_verify (pass) của $cid ở trạng thái current trên HEAD."
          missing_ev_vi="CHƯA KIỂM: biên nhận flow-attestation/v1 đạt current cho phần còn thiếu ($sem_st / $live_st) trên HEAD sạch$([ "$auto_st" != "ACTIVE" ] && printf ' và auto-state được làm mới về ACTIVE hoặc tắt bằng flow.sh auto stop' || true)."
        elif [ "$auto_enf" = "1" ] && [ "$auto_st" != "ACTIVE" ]; then
          summary_vi="${done_plan_note}Biên nhận thẻ $cid đều đang current (semantic=$sem_note, live_verify=$live_st), nhưng tệp trạng thái .flow/auto-state đang ở mức '$auto_st' nên '/flow auto' vẫn chặn cho tới khi làm mới hoặc tắt."
          next_step_vi="Chạy 'flow.sh auto' để làm mới chính sách tự động về ACTIVE (hoặc chạy 'flow.sh auto stop' để về chế độ thủ công) khi người dùng xác nhận — không cần ký lại biên nhận của $cid."
          why_vi="Biên nhận của $cid đã current, nhưng auto-state='$auto_st' (do hợp đồng Stage 05 hoặc phân loại rủi ro thay đổi, hoặc tệp auto-state lỗi) vẫn giữ chốt chặn cưỡng chế của Flow."
          missing_ev_vi="Trạng thái .flow/auto-state hợp lệ ACTIVE (qua 'flow.sh auto' sau khi Stage 05 có receipt current) hoặc được tắt tường minh qua 'flow.sh auto stop'."
        else
          summary_vi="${done_plan_note}Thẻ $cid ($ctitle) đã hoàn tất (status: done, bằng chứng thực tế đạt ${ev_score}/2, semantic=$sem_note, live_verify=$live_st)."
          next_step_vi="Thực hiện bước tiếp theo của dự án: '$na' (chỉ chạy lệnh khi người dùng xác nhận)."
          why_vi="Thẻ $cid đã thỏa mãn cổng kiểm tra và bằng chứng thực tế hiện tại."
          missing_ev_vi="Nếu còn thẻ todo khác thì hoàn tất bằng chứng chạy thật cho thẻ đó; nếu toàn bộ thẻ đã xong thì ghi đúc kết vào RETRO.md qua '/flow retro'."
        fi
      fi
    elif [ "$idx" -lt 0 ]; then
      # Planning not started yet — check brownfield inspection file (blocked OR clean) OR existing codebase markers!
      local bf_markers=""
      who_acts_vi="$who_open_vi"
      if [ -f "$FLOW_DIR/00-inspect.md" ] && ! inspect_gate_clean; then
        local insp_out insp_fill insp_box
        insp_out="$(scan_gate "$FLOW_DIR/00-inspect.md" 2>/dev/null || true)"
        insp_fill="$(printf '%s\n' "$insp_out" | awk '/unfilled \[FILL\]/{f=1;next} f && /^      L/{sub(/^      /,""); print; exit}')"
        insp_box="$(printf '%s\n' "$insp_out" | awk '/unchecked gate boxes/{f=1;next} f && /^      L/{sub(/^      /,""); print; exit}')"
        summary_vi="Repo có sẵn mã nguồn đang dừng ở bản khảo sát hiện trạng flow/00-inspect.md chưa sạch lỗi gate."
        question_vi="Nếu phạm vi thay đổi nhỏ (delta) cần làm trên repo hiện có còn 1 điểm nghiệp vụ chưa rõ thì chốt đúng 1 câu đó."
        next_step_vi="Hoàn tất thông tin khảo sát thật trong flow/00-inspect.md (${insp_fill:+xóa [FILL] từ $insp_fill; }${insp_box:+tích '- [x]' từ $insp_box}) rồi chạy 'flow.sh assess' (khi người dùng xác nhận)."
        why_vi="Bản khảo sát brownfield flow/00-inspect.md phải qua cổng cơ học trước khi mở kế hoạch thay đổi nhỏ để không phá vỡ hệ thống sẵn có."
        missing_ev_vi="CHƯA KIỂM: file flow/00-inspect.md hết sạch [FILL: ...] và tích đủ '- [x]' dựa trên mã nguồn thật trong repo; ở bước giao hàng vẫn cần bằng chứng chạy thật ($done_short)."
      elif [ -f "$FLOW_DIR/00-inspect.md" ] && inspect_gate_clean; then
        summary_vi="Bản khảo sát hiện trạng brownfield flow/00-inspect.md đã PASS cổng cơ học; hiện chưa mở Stage 00 (flow/00-idea.md) (loại: $ptype, chế độ: $mode_val)."
        question_vi="CHỈ hỏi ĐÚNG 1 câu duy nhất nếu thay đổi nhỏ (delta) trên repo còn 1 quyết định phạm vi quan trọng chưa chốt (TUYỆT ĐỐI không hỏi gộp thêm câu thứ hai chọn 'work hay teach'; đưa đề xuất 'flow.sh next' vào mục Việc tiếp theo của thẻ)."
        next_step_vi="Khi người dùng xác nhận, chạy 'flow.sh next' (hoặc bật 'flow.sh mode work' trước nếu muốn AI soạn nháp) để mở Stage 00 (flow/00-idea.md) nối tiếp từ bản khảo sát flow/00-inspect.md."
        why_vi="Cổng khảo sát hiện trạng flow/00-inspect.md đã sạch nên dự án sẵn sàng mở Stage 00 để khóa phạm vi thay đổi nhỏ."
        missing_ev_vi="CHƯA KIỂM: file flow/00-idea.md được mở và điền nội dung thật, tích '- [x]' tại ## Gate; ở bước giao hàng vẫn cần bằng chứng chạy thật ($done_short)."
      elif bf_markers="$(_vi_detect_brownfield_markers)"; then
        summary_vi="Repo ĐÃ CÓ SẴN MÃ NGUỒN ($bf_markers) nhưng chưa có thư mục flow/ và chưa chạy khảo sát hiện trạng flow/00-inspect.md (loại: $ptype, chế độ: $mode_val)."
        question_vi="CHỈ hỏi ĐÚNG 1 câu quyết định nghiệp vụ/phạm vi quan trọng nhất còn chưa rõ của thay đổi nhỏ trên repo này (TUYỆT ĐỐI không hỏi gộp thêm câu thứ hai về 'work hay teach'; đưa đề xuất chạy '/flow assess' vào mục Việc tiếp theo của thẻ)."
        next_step_vi="Sau khi chốt 1 quyết định trên và được người dùng đồng ý, chạy 'flow.sh assess' để khảo sát hiện trạng repo vào flow/00-inspect.md theo hướng thay đổi nhỏ (delta) trước khi mở kế hoạch 00..05 (không tự chạy lệnh ghi)."
        why_vi="Repo đã có code hiện hữu ($bf_markers); chạy '/flow assess' giúp khóa kiến trúc, test sẵn có và rủi ro trên repo cũ thay vì lên kế hoạch từ trang trắng."
        missing_ev_vi="CHƯA KIỂM: bản khảo sát flow/00-inspect.md sạch lỗi gate (đối chiếu code thật, không còn [FILL: ...], tích '- [x]'), tiếp theo là hợp đồng 05-contract.md và khi hoàn tất thẻ tính năng phải có bằng chứng chạy thật ($done_short)."
      else
        summary_vi="Dự án mới hoàn toàn (chưa có thư mục flow/ và chưa có mã nguồn sẵn; loại dự án: $ptype, chế độ mặc định: $mode_val)."
        question_vi="CHỈ hỏi ĐÚNG 1 câu duy nhất: nếu ý tưởng còn 1 quy tắc sản phẩm/phạm vi chưa chốt thì chỉ hỏi đúng 1 câu đó (TUYỆT ĐỐI không hỏi gộp thêm câu thứ hai chọn 'mode work hay teach' — chỉ hỏi xác nhận bật '/flow mode work' khi không còn quyết định sản phẩm nào bỏ ngỏ)."
        next_step_vi="Sau khi người dùng xác nhận, chạy 'flow.sh mode work' (nếu chọn AI soạn nháp) rồi chạy 'flow.sh next' để mở Stage 00 (flow/00-idea.md) — không tự chạy lệnh ghi khi chưa được đồng ý."
        why_vi="Dự án chưa khởi tạo Stage 00 nên cần khóa bài toán, người dùng mục tiêu và tiêu chí kiểm chứng trước khi viết code."
        missing_ev_vi="CHƯA KIỂM: file flow/00-idea.md được điền nội dung thật (xóa trọn các cụm [FILL: ...]), tích '- [x]' tại ## Gate; và khi hoàn tất sản phẩm phải có bằng chứng chạy thật ($done_short)."
      fi
    else
      # Planning stages 00..05 (or planning complete with 0 cards yet)
      local cur dwell st_rcp blocked="" s
      cur="$(stage_name_at "$idx")"
      dwell="$(_stage_dwell "$cur")"
      st_rcp="$(_vi_stage_receipt_probe "$cur")"
      if ! inspect_gate_clean; then
        blocked="00-inspect"
      else
        for s in $STAGES; do
          if [ ! -f "$FLOW_DIR/$s.md" ]; then
            stage_skipped "$s" && continue
            blocked="$s"; break
          fi
          if ! scan_gate "$FLOW_DIR/$s.md" >/dev/null 2>&1; then
            stage_skipped "$s" && continue
            blocked="$s"; break
          fi
          [ "$s" = "$cur" ] && break
        done
      fi
      if [ -n "$blocked" ]; then
        local gout first_fill first_box first_mid od_item
        gout="$(scan_gate "$FLOW_DIR/$blocked.md" 2>/dev/null || true)"
        first_fill="$(printf '%s\n' "$gout" | awk '/unfilled \[FILL\]/{f=1;next} f && /^      L/{sub(/^      /,""); print; exit}')"
        first_box="$(printf '%s\n' "$gout" | awk '/unchecked gate boxes/{f=1;next} f && /^      L/{sub(/^      /,""); print; exit}')"
        first_mid="$(printf '%s\n' "$gout" | grep -E '^  \[x\] ' | grep -vE 'unchecked gate boxes|unfilled \[FILL\]' | head -1 | sed -E 's/^  \[x\] //' || true)"
        od_item="$(_vi_first_open_decision "$FLOW_DIR/$blocked.md" || true)"
        if [ -n "$od_item" ]; then
          question_vi="$od_item"
          who_acts_vi="$who_open_vi"
        else
          question_vi="Không (chỉ cần xử lý lỗi gate cụ thể bên dưới, hoặc hỏi bật '/flow mode work' nếu người dùng đang kẹt tự sửa file ở chế độ teach)."
          who_acts_vi="$who_ready_vi"
        fi
        summary_vi="Đang ở giai đoạn kế hoạch '$cur'${dwell:+ (đã ở đây $dwell)}; cổng '$blocked' đang BLOCKED (stage semantic receipt: $st_rcp)."
        next_step_vi="Sửa lỗi gate trong flow/$blocked.md (${first_fill:+xóa và điền thật [FILL] tại $first_fill; }${first_mid:+xử lý '$first_mid'; }${first_box:+kiểm tra rồi tích '- [x]' tại $first_box}) sau đó chạy 'flow.sh next' (khi người dùng xác nhận)."
        why_vi="Cổng cơ học của flow/$blocked.md chưa sạch nên chưa thể mở bước tiếp theo."
        missing_ev_vi="File flow/$blocked.md sạch 100% [FILL: ...], không còn ô '- [ ]' bỏ sót (kể cả ## Open decisions), vượt qua kiểm tra ngữ nghĩa gate-examples.md$([ "$auto_enf" = "1" ] && printf ' và có biên nhận semantic_gate current' || true)."
      elif [ "$idx" -lt "$LAST_STAGE_IDX" ]; then
        local od_any=""
        od_any="$(_vi_first_open_decision || true)"
        if [ -n "$od_any" ]; then
          question_vi="$od_any"
          who_acts_vi="$who_open_vi"
        else
          who_acts_vi="$who_ready_vi"
        fi
        summary_vi="Giai đoạn '$cur'${dwell:+ ($dwell)} đã PASS cổng cơ học (stage semantic receipt: $st_rcp)."
        next_step_vi="Đối chiếu ngữ nghĩa flow/$cur.md với references/gate-examples.md, rồi chạy 'flow.sh next' để mở giai đoạn kế tiếp (chỉ chạy khi người dùng xác nhận)."
        why_vi="Cổng cơ học của flow/$cur.md đã sạch; cần xác nhận chất lượng nội dung thực tế trước khi chuyển giai đoạn."
        missing_ev_vi="Kiểm tra ngữ nghĩa không có trích dẫn bịa hay hạ bậc độ khó giả (grade-laundering)$([ "$auto_enf" = "1" ] && printf ', kèm biên nhận attest semantic cho %s' "$cur" || true)."
      else
        local od_post=""
        od_post="$(_vi_first_open_decision || true)"
        if [ -n "$od_post" ]; then
          question_vi="$od_post"
          who_acts_vi="$who_open_vi"
        else
          who_acts_vi="$who_ready_vi"
        fi
        summary_vi="Toàn bộ 6 giai đoạn kế hoạch (00-idea -> 05-contract) đã PASS cổng cơ học, hiện chưa cắt thẻ việc nào (cards: 0)."
        next_step_vi="Khi người dùng xác nhận, chạy 'flow.sh card' để tạo thẻ việc C-001 theo đúng FRn trong PRD và hợp đồng 05-contract.md."
        why_vi="Kế hoạch và hợp đồng kỹ thuật (seam) đã khóa xong; bước tiếp theo là chia lát cắt nhỏ độc lập (card) để bắt đầu code và kiểm chứng."
        missing_ev_vi="CHƯA KIỂM: các thẻ cards/C-NNN.md được điền rõ Scope, Independent test, Allowed files, Verify và Done-evidence ($done_short)."
      fi
    fi

    [ -n "$who_acts_vi" ] || who_acts_vi="$who_ready_vi"

    echo
    echo "tóm tắt: $summary_vi"
    echo "quyết định cần chốt (tối đa 1): $question_vi"
    echo
    echo "--- THẺ BƯỚC TIẾP THEO (chỉ hướng dẫn — không tự chạy lệnh ghi) ---"
    echo "Web đã đổi: $web_changed_vi"
    echo "Việc tiếp theo: $next_step_vi"
    echo "Ai làm: $who_acts_vi"
    echo "Vì sao: $why_vi"
    echo "Bằng chứng còn thiếu: $missing_ev_vi"
    echo "-------------------------------------------------------------------"
    echo
    echo "NEXT -> $na"
    echo "NEXT_VERB=$nv"
  } | _redact_secrets
  _emit_pin
}