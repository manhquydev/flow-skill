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

_vi_one_line_clean() { # $1 text, $2 max chars (default 200)
  local max="${2:-200}"
  printf '%s\n' "${1:-}" | tr '\r\n\t' '   ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//' | cut -c1-"$max"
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
    pkg_name="$(grep -m1 -E '"name"[[:space:]]*:' "$ROOT/package.json" 2>/dev/null | sed -E 's/.*"name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/' | tr -d '\r')"
    [ -n "$pkg_name" ] && detail="gói '$pkg_name'"
  fi
  if [ -f "$ROOT/index.html" ]; then
    html_title="$(grep -m1 -i '<title>' "$ROOT/index.html" 2>/dev/null | sed -E 's/.*<[Tt][Ii][Tt][Ll][Ee]>([^<]+)<\/[Tt][Ii][Tt][Ll][Ee]>.*/\1/' | tr -d '\r')"
    html_title="$(_vi_one_line_clean "$html_title" 60)"
    if [ -n "$html_title" ]; then
      [ -n "$detail" ] && detail="$detail, "
      detail="${detail}trang '$html_title'"
    fi
  fi
  if [ -d "$ROOT/src" ]; then
    src_files="$(ls "$ROOT/src" 2>/dev/null | head -4 | tr '\n' ',' | sed -E 's/,$//; s/,/, /g')"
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

_vi_first_open_decision() { # optional $1 specific stage file; else scan 02/03/05
  local target="${1:-}" files="" f body line
  if [ -n "$target" ] && [ -f "$target" ]; then
    files="$target"
  else
    for s in 02-scope 03-prd 05-contract; do
      [ -f "$FLOW_DIR/$s.md" ] && files="$files $FLOW_DIR/$s.md"
    done
  fi
  for f in $files; do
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
  # Prints: sem_status|sem_survived_oos|live_status|stage05_status|git_clean_state|head_short
  local cid="$1" sp lp ap rp05 head="" sem_st="missing" sem_rev="" sem_oos=0 live_st="missing" st05="missing" wt="nongit"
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
      # Call without command substitution first to read _ATT_R_subject_revision
      _ATT_R_subject_revision=""
      if _att_receipt_status "$sp" semantic_gate card "$cid" >/dev/null 2>&1; then
        sem_st="current"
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
  printf '%s|%s|%s|%s|%s|%s\n' "$sem_st" "$sem_oos" "$live_st" "$st05" "$wt" "$hshort"
)

_vi_pick_focus_card() { # echoes C-NNN or empty
  local infl id ts f best_done="" anomaly_done="" ptype ev host probe sem_st live_st auto_st
  ptype="$(get_project_type)"
  auto_st="$(_att_auto_state_read 2>/dev/null || echo INACTIVE)"
  infl="$(_inflight_file)"
  if [ -f "$infl" ]; then
    while read -r id ts; do
      [ -n "$id" ] || continue
      f="$(resolve_card_file "$id" 2>/dev/null || true)"
      [ -n "$f" ] && [ -f "$f" ] || continue
      if [ "$(card_status "$f")" != "done" ]; then
        printf '%s' "$id"
        return 0
      fi
    done < "$infl"
  fi
  for f in "$CARDS_DIR"/C-*.md; do
    [ -e "$f" ] || continue
    id="$(basename "$f" .md)"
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
        IFS='|' read -r sem_st _ live_st _ _ _ <<EOF
$probe
EOF
        case "$sem_st" in
          stale|red|invalid) anomaly_done="$id" ;;
          missing) [ "$auto_st" = "ACTIVE" ] && anomaly_done="$id" ;;
        esac
        if [ -z "$anomaly_done" ]; then
          case "$live_st" in
            interrupted|red|invalid) anomaly_done="$id" ;;
            stale) [ "$auto_st" = "ACTIVE" ] && anomaly_done="$id" ;;
            missing) [ "$auto_st" = "ACTIVE" ] && anomaly_done="$id" ;;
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
  local idx mode_val ptype auto_st done_short na nv
  idx="$(current_stage_idx)"
  mode_val="$(_vi_mode_value)"
  ptype="$(get_project_type)"
  auto_st="$(_att_auto_state_read 2>/dev/null || echo INACTIVE)"
  done_short="$(_vi_done_def_short "$ptype")"
  na="$(_next_action)"
  nv="$(_next_verb_from "$na")"

  {
    echo "flow ${caller} (tóm tắt tiếng Việt — chỉ đọc, không tự chạy lệnh ghi)"
    echo "  project: $ROOT"
    echo "  mode:    $mode_val | type: $ptype | auto: $auto_st"

    # Foreign live lock check (advisory STOP; never blocks read-only status/resume)
    local me lock_active=0 lock_age=0
    me="$(flow_lock_owner)"
    if _read_lock && [ -n "$LOCK_OWNER" ] && [ "$LOCK_OWNER" != "$me" ]; then
      lock_age=$(( $(_now) - LOCK_TS ))
      [ "$lock_age" -lt 0 ] && lock_age=0
      if [ "$lock_age" -lt "$FLOW_LOCK_TTL" ]; then
        lock_active=1
      fi
    fi

    local summary_vi="" question_vi="Không (đã đủ thông tin trong repo để hướng dẫn bước kế)."
    local next_step_vi="" why_vi="" missing_ev_vi=""

    if [ "$lock_active" -eq 1 ]; then
      summary_vi="Phát hiện phiên khác [$LOCK_OWNER] vừa thao tác ${lock_age}s trước (lệnh '${LOCK_CMD:-?}')."
      question_vi="Không — không tự cưỡng bức mở khóa khi phiên kia còn đang hoạt động."
      next_step_vi="DỪNG (STOP) lệnh ghi và chờ/đóng phiên đang giữ khóa (chỉ chạy 'flow.sh unlock' nếu chắc chắn phiên kia đã tắt hẳn; tuyệt đối không dùng FLOW_FORCE)."
      why_vi="Hai phiên cùng sửa thư mục flow/ sẽ làm hỏng trạng thái kế hoạch và cổng kiểm chứng."
      missing_ev_vi="Khóa flow/.lock được giải phóng an toàn trước khi chạy lệnh chuyển bước tiếp theo."
    elif [ -n "$explicit_card" ] || { [ "$idx" -ge "$LAST_STAGE_IDX" ] && planning_complete && [ "$(highest_card)" -gt 0 ]; }; then
      local cid="$explicit_card"
      [ -n "$cid" ] || cid="$(_vi_pick_focus_card)"
      local cfile="$CARDS_DIR/$cid.md"
      local cst ctitle cscope callowed verify_raw v_total v_done v_first infl_file is_inflight=0
      cst="$(card_status "$cfile")"
      ctitle="$(grep -m1 -E '^#[[:space:]]' "$cfile" 2>/dev/null | tr -d '\r' | sed -E -e 's/^#[[:space:]]*[Cc]-[0-9]+//' -e 's/^[[:space:]]+//' -e 's/^(-|:|—)[[:space:]]*//' -e 's/[[:space:]]*$//')"
      [ -n "$ctitle" ] || ctitle="$cid"
      cscope="$(awk '/^## Scope/{f=1; next} f && /^## /{f=0} f && NF{print}' "$cfile" 2>/dev/null | head -2)"
      cscope="$(_vi_one_line_clean "$cscope" 180)"
      callowed="$(awk '/^## Allowed files/{f=1; next} f && /^## /{f=0} f && NF{print}' "$cfile" 2>/dev/null | head -2)"
      callowed="$(_vi_one_line_clean "$callowed" 140)"
      verify_raw="$(awk '/^## Verify/{f=1; next} f && /^## /{f=0} f{print}' "$cfile" 2>/dev/null | tr -d '\r')"
      v_total="$(printf '%s\n' "$verify_raw" | grep -cE '^[[:space:]]*- \[[ xX]\]' || true)"
      v_done="$(printf '%s\n' "$verify_raw" | grep -cE '^[[:space:]]*- \[[xX]\]' || true)"
      v_first="$(printf '%s\n' "$verify_raw" | grep -m1 -E '^[[:space:]]*- \[ \]' | sed -E 's/^[[:space:]]*- \[ \][[:space:]]*//' || true)"
      [ -n "$v_first" ] || v_first="$(printf '%s\n' "$verify_raw" | grep -m1 -E '^[[:space:]]*- \[[xX]\]' | sed -E 's/^[[:space:]]*- \[[xX]\][[:space:]]*//' || true)"
      v_first="$(_vi_one_line_clean "$v_first" 120)"
      infl_file="$(_inflight_file)"
      if [ -f "$infl_file" ] && grep -q "^$cid " "$infl_file" 2>/dev/null && [ "$cst" != "done" ]; then
        is_inflight=1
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

      local rprobe sem_st sem_oos live_st st05 wt_state head_short
      rprobe="$(_vi_card_receipt_probe "$cid")"
      IFS='|' read -r sem_st sem_oos live_st st05 wt_state head_short <<EOF
$rprobe
EOF

      local od_left=""
      od_left="$(_vi_first_open_decision || true)"
      if [ -n "$od_left" ]; then
        question_vi="$od_left"
      else
        question_vi="Không (phạm vi, hợp đồng kỹ thuật và trạng thái thẻ đã có sẵn trong repo; không cần transcript phiên cũ)."
      fi

      local st_label="${cst:-unknown}"
      [ "$is_inflight" -eq 1 ] && st_label="${st_label} (đang làm dở / in-flight)"
      local sem_note="$sem_st"
      [ "$sem_st" = "current" ] && [ "$sem_oos" = "1" ] && sem_note="current (HỢP LỆ — giữ nguyên hiệu lực qua commit mới ngoài phạm vi card, KHÔNG bị stale)"

      echo "  card:    $cid — $ctitle [status: $st_label]"
      [ -n "$cscope" ] && echo "  scope:   $cscope"
      [ -n "$callowed" ] && echo "  files:   $callowed"
      echo "  verify:  ${v_done}/${v_total} mục đã tích${v_first:+ (lệnh: $v_first)} | evidence_score: ${ev_score}/2$([ "$green_test_only" -eq 1 ] && printf ' [THIẾU URL WEB CHẠY THẬT — mới có log test/local]' || true)"
      echo "  receipt: stage_05_semantic=$st05 | card_semantic=$sem_note | card_live_verify=$live_st | git=$wt_state${head_short:+@$head_short}"

      if [ "$cst" != "done" ]; then
        if [ "$green_test_only" -eq 1 ]; then
          summary_vi="Thẻ $cid ($ctitle) vẫn ở trạng thái '$cst'; mục ## Evidence mới chỉ có log test xanh hoặc máy cục bộ, chưa có URL web triển khai thực tế."
          next_step_vi="CHƯA ĐƯỢC chốt 'done' cho $cid; triển khai/mở bản web chạy thật, kiểm tra HTTP/curl thực tế lấy phản hồi + exit 0, cập nhật ## Evidence trong cards/$cid.md rồi mới chạy 'flow.sh card done $cid' (khi người dùng xác nhận)."
          why_vi="Dự án loại 'web' bắt buộc có bằng chứng trạng thái thực tế ngoài thế giới thực (URL chạy thật + phản hồi HTTP/curl); test xanh không thay được bằng chứng chạy thật và chốt xong lúc này là báo xong sai (false-done)."
          missing_ev_vi="Trong cards/$cid.md (mục ## Evidence): cần dán URL web triển khai thật (không dùng localhost/example.com) + lệnh & kết quả kiểm tra HTTP/curl thật kèm exit 0${card_fills:+, và xóa [FILL] tại L$card_fills}."
        elif [ -n "$card_fills" ]; then
          summary_vi="Thẻ $cid ($ctitle) còn ô [FILL] chưa điền tại dòng L$card_fills (status: $st_label)."
          next_step_vi="Điền thật các mục [FILL: ...] trong cards/$cid.md (bắt đầu từ L$card_fills, giới hạn trong Allowed files: ${callowed:-chưa khai báo}), sau đó làm và chạy Verify trước khi gọi 'flow.sh check $cid'."
          why_vi="Thẻ việc còn placeholder [FILL] nên cổng cơ học sẽ chặn để tránh làm khi phạm vi thẻ chưa rõ."
          missing_ev_vi="Xóa hết cụm [FILL: ...] trong cards/$cid.md, chạy tích đủ '- [x]' tại ## Verify và dán bằng chứng thực tế vào ## Evidence ($done_short)."
        else
          summary_vi="Kế hoạch 00..05 đã PASS; thẻ hiện tại là $cid ($ctitle) ở trạng thái '$st_label' (Verify: ${v_done}/${v_total}, Allowed files: ${callowed:-xem thẻ})."
          if [ "$is_inflight" -eq 1 ]; then
            next_step_vi="Tiếp tục hoàn thiện thẻ $cid trong phạm vi Allowed files (${callowed:-xem cards/$cid.md}), chạy thật các lệnh ở ## Verify${v_first:+ ($v_first)}, rồi dán bằng chứng chạy thật vào ## Evidence trước khi chạy 'flow.sh card done $cid' (chờ người dùng xác nhận)."
          else
            next_step_vi="Khi người dùng đồng ý bắt đầu, chạy 'flow.sh card start $cid', triển khai trong Allowed files (${callowed:-xem cards/$cid.md}), chạy ## Verify và dán bằng chứng chạy thật vào ## Evidence trước khi chạy 'flow.sh card done $cid'."
          fi
          why_vi="Các cổng lập kế hoạch 00..05 đã sạch; $cid là thẻ việc tiếp theo/đang dở trên repo nhưng chưa có bằng chứng hoàn tất ngoài thực tế."
          missing_ev_vi="Tích đủ '- [x]' ở ## Verify (${v_done}/${v_total}) sau khi chạy thật VÀ thay '(empty until done)' ở ## Evidence trong cards/$cid.md bằng >=2 bằng chứng thực tế ($done_short)."
        fi
      else
        # Card has status: done — audit mechanical/world-state integrity AND v1 receipts!
        if [ "$ev_empty" -eq 1 ] || [ "$ev_score" -lt 2 ] || [ "$green_test_only" -eq 1 ] || [ "$v_done" -lt "$v_total" ] || [ -n "$card_fills" ]; then
          summary_vi="CẢNH BÁO: cards/$cid.md đang ghi 'status: done' nhưng bằng chứng chạy thật chưa đạt chuẩn loại '$ptype' (Verify ${v_done}/${v_total}, score ${ev_score}/2, live_url=$has_live_url)."
          next_step_vi="KHÔNG công nhận $cid đã hoàn tất; bổ sung kiểm chứng chạy thật ngoài thực tế vào ## Evidence (và tích đủ Verify) rồi chạy 'flow.sh check $cid' (chờ người dùng xác nhận)."
          why_vi="Dòng 'status: done' trên giấy hoặc kết quả unit test xanh không đủ làm bằng chứng hoàn tất cho dự án '$ptype' (test xanh không thay được bằng chứng chạy thật)."
          missing_ev_vi="Bằng chứng thực tế hợp lệ trong cards/$cid.md (## Evidence): $done_short."
        elif [ "$live_st" = "interrupted" ]; then
          summary_vi="Thẻ $cid có phiên kiểm chứng live_verify bị gián đoạn (còn dấu attempt chưa thu hồi)."
          next_step_vi="Kiểm tra tiến trình kiểm chứng dở rồi chạy 'flow.sh attest recover $cid' và ký lại 'flow.sh attest live-verify $cid ...' khi người dùng xác nhận."
          why_vi="Biên nhận live_verify đang ở trạng thái interrupted nên '/flow auto' và bàn giao tự động sẽ chặn để bảo toàn tính toàn vẹn."
          missing_ev_vi="Thu hồi attempt dở và có biên nhận live_verify trạng thái current (pass) tại HEAD hiện tại."
        elif [ "$sem_st" = "stale" ] || [ "$sem_st" = "red" ] || [ "$sem_st" = "invalid" ]; then
          summary_vi="Thẻ $cid ($ctitle) có status: done nhưng biên nhận semantic_gate đã bị '$sem_st' (live_verify='$live_st', auto='$auto_st') trên HEAD hiện tại."
          next_step_vi="KHÔNG coi $cid đã đạt bàn giao tự động (unverified); rà soát lại thay đổi trong phạm vi $cid trên HEAD hiện tại rồi chạy ký lại 'flow.sh attest semantic --card $cid ...' và 'flow.sh attest live-verify $cid ...' (chỉ chạy khi người dùng xác nhận)."
          why_vi="Sau thời điểm ký receipt trước đó, file thuộc phạm vi/hợp đồng của $cid (hoặc trạng thái sạch của cây Git: $wt_state) đã thay đổi khiến biên nhận semantic_gate chuyển sang '$sem_st' (cũ/không còn khớp code mới)."
          missing_ev_vi="Biên nhận flow-attestation/v1 mới đạt 'current' (pass) cho semantic_gate và live_verify của $cid trên commit HEAD sạch hiện tại (receipt cũ hoặc test xanh không thay được bằng chứng chạy thật ở commit mới)."
        elif [ "$sem_st" = "current" ] && [ "$sem_oos" = "1" ]; then
          summary_vi="Thẻ $cid ($ctitle, status: done) giữ nguyên biên nhận ngữ nghĩa semantic_gate = current (pass, KHÔNG bị cũ/stale) sau commit mới ngoài phạm vi card (stage 05-contract semantic=$st05, live_verify=$live_st, auto=$auto_st)."
          if [ "$auto_st" = "ACTIVE" ] || [ "$live_st" = "stale" ]; then
            next_step_vi="KHÔNG cần ký lại semantic_gate cho $cid (vì commit ngoài phạm vi không làm cũ semantic receipt); nếu cần chốt bàn giao tự động '/flow auto' (handoff-evidence = verified) tại HEAD mới thì chỉ chạy lại 'flow.sh attest live-verify $cid ...', còn ở chế độ thủ công (auto: INACTIVE) có thể sang thẻ kế hoặc 'flow.sh retro' (khi người dùng xác nhận)."
            why_vi="Cơ chế _att_card_paths_survive xác nhận mọi file và hợp đồng thuộc phạm vi $cid không bị đụng tới ở commit mới nên semantic_gate vẫn current; riêng live_verify trong chuẩn receipt v1 luôn gắn cứng với đúng mã commit HEAD (hiện là '$live_st')."
            missing_ev_vi="Biên nhận semantic_gate KHÔNG thiếu (đang current/pass); chỉ khi bật '/flow auto' hoặc cần handoff-evidence đạt 'verified' ngay tại HEAD mới thì mới cần thêm 1 lần chạy thật 'attest live-verify' tại HEAD."
          else
            next_step_vi="KHÔNG cần ký lại semantic_gate cho $cid (vẫn current/pass qua commit ngoài phạm vi); chuyển sang thẻ tiếp theo hoặc chạy 'flow.sh retro' để đúc kết bài học (khi người dùng xác nhận)."
            why_vi="Commit mới nằm ngoài phạm vi file và hợp đồng của $cid nên biên nhận semantic_gate giữ nguyên hiệu lực current theo quy tắc kế thừa nhánh của receipt v1."
            missing_ev_vi="Không thiếu biên nhận semantic_gate cho $cid; nếu muốn bật '/flow auto' thì cần thêm biên nhận live_verify chạy thật tại HEAD (hoặc hoàn tất RETRO.md khi đóng vòng)."
          fi
        elif [ "$auto_st" = "ACTIVE" ] && { [ "$sem_st" != "current" ] || [ "$live_st" != "current" ]; }; then
          summary_vi="Thẻ $cid có status: done nhưng chế độ auto đang ACTIVE mà biên nhận chưa đủ (semantic=$sem_st, live_verify=$live_st)."
          next_step_vi="Ký bổ sung biên nhận còn thiếu ('flow.sh attest semantic --card $cid ...' / 'flow.sh attest live-verify $cid ...') trên cây Git sạch trước khi tiếp tục '/flow auto' (chờ người dùng xác nhận)."
          why_vi="Khi '/flow auto' đang bật, cả hai biên nhận semantic_gate và live_verify đều bắt buộc ở trạng thái current tại HEAD."
          missing_ev_vi="Biên nhận flow-attestation/v1 trạng thái current (pass) cho phần còn '$sem_st'/'$live_st' trên HEAD sạch."
        else
          summary_vi="Thẻ $cid ($ctitle) đã hoàn tất hợp lệ (status: done, bằng chứng thực tế đạt ${ev_score}/2, semantic=$sem_st, live_verify=$live_st)."
          next_step_vi="Thực hiện bước tiếp theo của dự án: '$na' (chỉ chạy lệnh khi người dùng xác nhận)."
          why_vi="Thẻ $cid đã thỏa mãn cổng kiểm tra và bằng chứng thực tế hiện tại."
          missing_ev_vi="Nếu còn thẻ todo khác thì hoàn tất bằng chứng chạy thật cho thẻ đó; nếu toàn bộ thẻ đã xong thì ghi đúc kết vào RETRO.md qua '/flow retro'."
        fi
      fi
    elif [ "$idx" -lt 0 ]; then
      # Planning not started yet — check brownfield inspection file OR existing codebase markers!
      local bf_markers=""
      if [ -f "$FLOW_DIR/00-inspect.md" ] && ! inspect_gate_clean; then
        local insp_out insp_fill insp_box
        insp_out="$(scan_gate "$FLOW_DIR/00-inspect.md" 2>/dev/null || true)"
        insp_fill="$(printf '%s\n' "$insp_out" | awk '/unfilled \[FILL\]/{f=1;next} f && /^      L/{sub(/^      /,""); print; exit}')"
        insp_box="$(printf '%s\n' "$insp_out" | awk '/unchecked gate boxes/{f=1;next} f && /^      L/{sub(/^      /,""); print; exit}')"
        summary_vi="Repo có sẵn mã nguồn đang dừng ở bản khảo sát hiện trạng flow/00-inspect.md chưa sạch lỗi gate."
        question_vi="Nếu phạm vi thay đổi nhỏ (delta) cần làm trên repo hiện có còn 1 điểm nghiệp vụ chưa rõ thì chốt đúng 1 câu đó."
        next_step_vi="Hoàn tất thông tin khảo sát thật trong flow/00-inspect.md (${insp_fill:+xóa [FILL] từ $insp_fill; }${insp_box:+tích '- [x]' từ $insp_box}) rồi chạy 'flow.sh assess' (khi người dùng xác nhận)."
        why_vi="Bản khảo sát brownfield flow/00-inspect.md phải qua cổng cơ học trước khi mở kế hoạch thay đổi nhỏ để không phá vỡ hệ thống sẵn có."
        missing_ev_vi="File flow/00-inspect.md hết sạch [FILL: ...] và tích đủ '- [x]' dựa trên mã nguồn thật trong repo; ở bước giao hàng vẫn cần bằng chứng chạy thật ($done_short)."
      elif bf_markers="$(_vi_detect_brownfield_markers)"; then
        summary_vi="Repo ĐÃ CÓ SẴN MÃ NGUỒN ($bf_markers) nhưng chưa có thư mục flow/ và chưa chạy khảo sát hiện trạng flow/00-inspect.md (loại: $ptype, chế độ: $mode_val)."
        question_vi="Hỏi tối đa 1 quyết định nghiệp vụ/phạm vi quan trọng nhất còn chưa rõ của thay đổi nhỏ trên repo này (kèm xác nhận chạy khảo sát '/flow assess' và bật '/flow mode work' nếu muốn AI soạn nháp)."
        next_step_vi="Chốt 1 quyết định còn thiếu (nếu có), sau đó chạy 'flow.sh assess' để khảo sát hiện trạng repo vào flow/00-inspect.md theo hướng thay đổi nhỏ (delta) trước khi mở các bước kế hoạch (chờ người dùng xác nhận, không tự chạy lệnh ghi)."
        why_vi="Repo đã có code hiện hữu ($bf_markers); chạy '/flow assess' giúp khóa kiến trúc, test sẵn có và rủi ro trên repo cũ thay vì lên kế hoạch từ trang trắng."
        missing_ev_vi="Bản khảo sát flow/00-inspect.md sạch lỗi gate (đối chiếu code thật, không còn [FILL: ...], tích '- [x]') và khi hoàn tất thẻ tính năng phải có bằng chứng chạy thật ($done_short)."
      else
        summary_vi="Dự án mới hoàn toàn (chưa có thư mục flow/ và chưa có mã nguồn sẵn; loại dự án: $ptype, chế độ mặc định: $mode_val)."
        question_vi="Hỏi tối đa 1 quyết định phạm vi quan trọng nhất còn thiếu của ý tưởng web (kèm xác nhận muốn AI soạn nháp từng bước với '/flow mode work' hay tự điền ở chế độ 'teach')."
        next_step_vi="Sau khi người dùng xác nhận, chạy 'flow.sh mode work' (nếu chọn AI soạn nháp) rồi chạy 'flow.sh next' để mở Stage 00 (flow/00-idea.md) — không tự chạy lệnh ghi khi chưa được đồng ý."
        why_vi="Dự án chưa khởi tạo Stage 00 nên cần khóa bài toán, người dùng mục tiêu và tiêu chí kiểm chứng trước khi viết code."
        missing_ev_vi="File flow/00-idea.md được điền nội dung thật (xóa trọn các cụm [FILL: ...]), tích '- [x]' tại ## Gate; và khi hoàn tất sản phẩm phải có bằng chứng chạy thật ($done_short)."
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
        else
          question_vi="Không (chỉ cần xử lý lỗi gate cụ thể bên dưới, hoặc hỏi bật '/flow mode work' nếu người dùng đang kẹt tự sửa file ở chế độ teach)."
        fi
        summary_vi="Đang ở giai đoạn kế hoạch '$cur'${dwell:+ (đã ở đây $dwell)}; cổng '$blocked' đang BLOCKED (stage semantic receipt: $st_rcp)."
        next_step_vi="Sửa lỗi gate trong flow/$blocked.md (${first_fill:+xóa và điền thật [FILL] tại $first_fill; }${first_mid:+xử lý '$first_mid'; }${first_box:+kiểm tra rồi tích '- [x]' tại $first_box}) sau đó chạy 'flow.sh next' (khi người dùng xác nhận)."
        why_vi="Cổng cơ học của flow/$blocked.md chưa sạch nên chưa thể mở bước tiếp theo."
        missing_ev_vi="File flow/$blocked.md sạch 100% [FILL: ...], không còn ô '- [ ]' bỏ sót (kể cả ## Open decisions), vượt qua kiểm tra ngữ nghĩa gate-examples.md$([ "$auto_st" = "ACTIVE" ] && printf ' và có biên nhận semantic_gate current' || true)."
      elif [ "$idx" -lt "$LAST_STAGE_IDX" ]; then
        local od_any=""
        od_any="$(_vi_first_open_decision || true)"
        [ -n "$od_any" ] && question_vi="$od_any"
        summary_vi="Giai đoạn '$cur'${dwell:+ ($dwell)} đã PASS cổng cơ học (stage semantic receipt: $st_rcp)."
        next_step_vi="Đối chiếu ngữ nghĩa flow/$cur.md với references/gate-examples.md, rồi chạy 'flow.sh next' để mở giai đoạn kế tiếp (chỉ chạy khi người dùng xác nhận)."
        why_vi="Cổng cơ học của flow/$cur.md đã sạch; cần xác nhận chất lượng nội dung thực tế trước khi chuyển giai đoạn."
        missing_ev_vi="Kiểm tra ngữ nghĩa không có trích dẫn bịa hay hạ bậc độ khó giả (grade-laundering)$([ "$auto_st" = "ACTIVE" ] && printf ', kèm biên nhận attest semantic cho %s' "$cur" || true)."
      else
        summary_vi="Toàn bộ 6 giai đoạn kế hoạch (00-idea -> 05-contract) đã PASS cổng cơ học, hiện chưa cắt thẻ việc nào (cards: 0)."
        next_step_vi="Khi người dùng xác nhận, chạy 'flow.sh card' để tạo thẻ việc C-001 theo đúng FRn trong PRD và hợp đồng 05-contract.md."
        why_vi="Kế hoạch và hợp đồng kỹ thuật (seam) đã khóa xong; bước tiếp theo là chia lát cắt nhỏ độc lập (card) để bắt đầu code và kiểm chứng."
        missing_ev_vi="Các thẻ cards/C-NNN.md được điền rõ Scope, Independent test, Allowed files, Verify và Done-evidence ($done_short)."
      fi
    fi

    echo
    echo "tóm tắt: $summary_vi"
    echo "quyết định cần chốt (tối đa 1): $question_vi"
    echo
    echo "--- THẺ BƯỚC TIẾP THEO (chỉ hướng dẫn — không tự chạy lệnh ghi) ---"
    echo "Việc tiếp theo: $next_step_vi"
    echo "Vì sao: $why_vi"
    echo "Bằng chứng còn thiếu: $missing_ev_vi"
    echo "-------------------------------------------------------------------"
    echo
    echo "NEXT -> $na"
    echo "NEXT_VERB=$nv"
  } | _redact_secrets
  _emit_pin
}