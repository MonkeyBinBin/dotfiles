#!/usr/bin/env bash
set -euo pipefail

# 同步 AI CLI 工具的設定檔：
# - 目標檔不存在 → 直接從 .example 複製
# - claude：~/.claude/settings.json 用 jq 智慧合併（permissions/hooks 取聯集，不覆蓋 plugins、MCP servers）
# - codex：~/.codex/config.toml 用 python3 覆蓋範本列出的權限 key 與 profile，其餘內容原樣保留
# - antigravity：~/.gemini/antigravity-cli/settings.json 與 claude 共用 jq 合併規則（permissions 取聯集）；
#   agy 的權限規則不展開 ~，範本中的 `(~/` 會先替換成 $HOME；新建檔案權限設為 600（與 agy 自建時相同）
# - 範本拿掉的舊權限規則列在 scripts/lib/retired-permissions.json，合併時從 claude／antigravity 的既存檔扣除
#   （合併是聯集，不列進清單的話舊規則會一直留在既存檔）
# - 合併結果與原檔相同時不寫入、不備份
#
# 用法：
#   scripts/sync-ai-cli-settings.sh [--dry-run] [--debug] [pkg ...]
#
# 預設處理 claude、codex、antigravity 套件，可指定子集合。
# 此腳本由 stow-wrap.sh 在部署完 AI CLI 套件後自動呼叫，亦可單獨執行。

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MERGE_FILTER="$REPO_ROOT/scripts/lib/merge-settings.jq"
CODEX_MERGE="$REPO_ROOT/scripts/lib/merge-codex-config.py"
RETIRED_RULES="$REPO_ROOT/scripts/lib/retired-permissions.json"
DEFAULT_PKGS=(claude codex antigravity)

DRY_RUN=0
DEBUG=0
pkgs=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run|-n) DRY_RUN=1; shift ;;
    --debug)      DEBUG=1; shift ;;
    --help|-h)
      sed -n '3,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    -*)
      echo "[sync-ai-cli-settings] Unknown flag: $1" >&2
      exit 2
      ;;
    *)
      pkgs+=("$1"); shift
      ;;
  esac
done

if [[ ${#pkgs[@]} -eq 0 ]]; then
  pkgs=("${DEFAULT_PKGS[@]}")
fi

# jq 為必要相依：缺少時直接報錯，避免靜默降級
if ! command -v jq >/dev/null 2>&1; then
  cat >&2 <<'MSG'
Error: jq not found in PATH.

sync-ai-cli-settings.sh 需要 jq 進行 settings.json 合併。
請先安裝後再重試：

  brew install jq      # macOS
  sudo apt-get install jq   # Debian/Ubuntu
MSG
  exit 2
fi

if [[ ! -f "$MERGE_FILTER" ]]; then
  echo "[sync-ai-cli-settings] merge filter not found: $MERGE_FILTER" >&2
  exit 1
fi

EXPANDED_EXAMPLE="$(mktemp)"
trap 'rm -f "$EXPANDED_EXAMPLE"' EXIT

log() { printf '[sync-ai-cli-settings] %s\n' "$*"; }
debug() { [[ $DEBUG -eq 1 ]] && printf '[sync-ai-cli-settings][debug] %s\n' "$*" >&2 || true; }

sync_pkg() {
  local pkg="$1"
  local rel file merger
  case "$pkg" in
    codex)       rel=".codex/config.toml";                    merger="python3（${CODEX_MERGE}）" ;;
    antigravity) rel=".gemini/antigravity-cli/settings.json"; merger="jq（${MERGE_FILTER}）" ;;
    *)           rel=".$pkg/settings.json";                   merger="jq（${MERGE_FILTER}）" ;;
  esac
  file="$(basename "$rel")"
  local example="$REPO_ROOT/config/$pkg/$rel.example"
  local target="$HOME/$rel"
  local example_label="$example"

  debug "pkg=$pkg example=$example target=$target"

  if [[ ! -f "$example" ]]; then
    log "skip ${pkg}: 範本不存在（${example}）"
    return 0
  fi

  # agy 權限規則的路徑需為絕對路徑：把範本中的 `(~/` 展開成 $HOME 後再複製／合併
  if [[ "$pkg" == "antigravity" ]]; then
    jq --arg home "$HOME" 'walk(if type == "string" then gsub("\\(~/"; "(\($home)/") else . end)' \
      "$example" > "$EXPANDED_EXAMPLE"
    example="$EXPANDED_EXAMPLE"
  fi

  if [[ ! -e "$target" ]]; then
    if [[ $DRY_RUN -eq 1 ]]; then
      log "[dry-run] ${pkg}: 將複製 ${example_label} → ${target}"
      return 0
    fi
    mkdir -p "$(dirname "$target")"
    cp "$example" "$target"
    [[ "$pkg" == "antigravity" ]] && chmod 600 "$target"
    log "$pkg: 已複製範本到 $target"
    return 0
  fi

  # 既存檔合併流程
  if [[ $DRY_RUN -eq 1 ]]; then
    log "[dry-run] ${pkg}: 將合併 ${example_label} → ${target}（${merger}）"
    return 0
  fi

  local backup tmp
  backup="${target}.bak.$(date +%Y%m%d-%H%M%S)"
  tmp="$(mktemp "${target}.XXXXXX")"

  # 先嘗試合併到 tmp，成功再備份原檔並覆蓋
  if merge_into "$pkg" "$example" "$target" > "$tmp"; then
    if cmp -s "$tmp" "$target"; then
      rm -f "$tmp"
      log "${pkg}: ${file} 已是最新，未變更"
      return 0
    fi
    cp -p "$target" "$backup"
    # 以 cat 覆寫保留原檔權限與 inode（mktemp 建立的檔案權限為 600）
    cat "$tmp" > "$target"
    rm -f "$tmp"
    log "${pkg}: 已合併 ${file}（備份：${backup}）"
  else
    rm -f "$tmp"
    echo "[sync-ai-cli-settings] $pkg: 合併失敗，未變更原檔" >&2
    return 1
  fi
}

merge_into() {
  local pkg="$1" example="$2" target="$3"
  case "$pkg" in
    codex) python3 -I "$CODEX_MERGE" "$example" "$target" ;;
    *)
      local retired='{}'
      if [[ -f "$RETIRED_RULES" ]]; then
        retired="$(jq -c --arg pkg "$pkg" '.[$pkg] // {}' "$RETIRED_RULES")" || return 1
      fi
      jq --slurpfile ex "$example" --argjson retired "$retired" -f "$MERGE_FILTER" "$target"
      ;;
  esac
}

exit_code=0
for pkg in "${pkgs[@]}"; do
  if ! sync_pkg "$pkg"; then
    exit_code=1
  fi
done

exit $exit_code
