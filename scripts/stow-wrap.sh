#!/usr/bin/env bash
set -euo pipefail

# Wrapper for GNU Stow
# - Reads .stow-global-ignore (repo or $HOME) and turns lines into --ignore=PATTERN
# - Always uses repo's `config/` as the stow -d source directory and `$HOME` as
#   the stow -t target directory. If `config/` is missing or contains no package
#   directories, the script exits with an error.
#
# Shared skills:
#   config/shared/skills/<skill>/ is the single source of truth for skills shared
#   across all AI CLI tools (claude, codex, antigravity). After stowing, this
#   script automatically symlinks each shared skill into the tool's skills dir
#   (~/.<tool>/skills/<skill>; antigravity: ~/.gemini/config/skills/<skill>).
#   Tool-specific skills (placed in config/<tool>/<same skills dir>/<skill>/) take
#   precedence and will not be overwritten. 'shared' is NOT a stow package.
#
# Usage examples:
#   chmod +x scripts/stow-wrap.sh
#   # stow the 'tmux' package located at repo/config/tmux
#   ./scripts/stow-wrap.sh tmux
#
#   # dry-run: show the stow command without executing
#   ./scripts/stow-wrap.sh --dry-run tmux
#
#   # debug: print ignore file/patterns and final command, then run
#   ./scripts/stow-wrap.sh --debug tmux
#
# Supported wrapper flags (not forwarded to stow):
#   --dry-run, -n   : print the stow command and exit
#   --debug         : print debugging information

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IGNORE_FILES=("$REPO_ROOT/.stow-global-ignore" "$HOME/.stow-global-ignore")

DRY_RUN=0
DEBUG=0
LIST_IGNORE=0

stow_args=()

# Parse wrapper-only flags; forward remaining args to stow
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run|-n)
      DRY_RUN=1
      shift
      ;;
    --debug)
      DEBUG=1
      shift
      ;;
    --list-ignore)
      LIST_IGNORE=1
      shift
      ;;
    --)
      shift
  # everything after -- is passed to stow as-is
      while [[ $# -gt 0 ]]; do
        stow_args+=("$1")
        shift
      done
      ;;
    *)
      stow_args+=("$1")
      shift
      ;;
  esac
done

# collect --ignore args from the first existing ignore file
IGNORE_ARGS=()
USED_IGNORE_FILE=""
for f in "${IGNORE_FILES[@]}"; do
  if [[ -f "$f" ]]; then
    USED_IGNORE_FILE="$f"
    while IFS= read -r line || [[ -n "$line" ]]; do
      # remove trailing CR if present
      line="${line%%$'\r'}"
      # trim whitespace using sed (portable)
      line="$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
      # skip empty lines and comments
      if [[ -z "$line" ]]; then
        continue
      fi
      if [[ "$line" =~ ^# ]]; then
        continue
      fi
      IGNORE_ARGS+=("--ignore=$line")
    done < "$f"
    break
  fi
done

# If stow is not available, print friendly advice and exit
if ! command -v stow >/dev/null 2>&1; then
  cat <<'MSG' >&2
Error: GNU stow not found in PATH.

Please install stow and re-run this script. On macOS with Homebrew:
  brew install stow

On Debian/Ubuntu:
  sudo apt-get install stow

If you have stow installed but it's not in your PATH, adjust your PATH or call stow directly.
MSG
  exit 2
fi

# Build final command array (stow + ignore patterns + forwarded args)
cmd=(stow)
if [[ ${#IGNORE_ARGS[@]} -gt 0 ]]; then
  cmd+=("${IGNORE_ARGS[@]}")
fi
if [[ ${#stow_args[@]} -gt 0 ]]; then
  cmd+=("${stow_args[@]}")
fi

# Use repo config/ as stow -d and validate it contains at least one package
CHOSEN_CONFIG_DIR="$REPO_ROOT/config"
if [[ ! -d "$CHOSEN_CONFIG_DIR" ]]; then
  echo "Error: config directory not found: $CHOSEN_CONFIG_DIR" >&2
  echo "Create 'config/' with at least one stow package." >&2
  exit 1
fi

# Ensure there is at least one subdirectory (package) under config/
found_pkg=0
shopt -s nullglob
for d in "$CHOSEN_CONFIG_DIR"/*/; do
  if [[ -d "$d" ]]; then
    found_pkg=1
    break
  fi
done
shopt -u nullglob

if [[ $found_pkg -eq 0 ]]; then
  echo "Error: no stow packages found in $CHOSEN_CONFIG_DIR" >&2
  echo "Add a package directory (e.g. 'tmux/') inside config/." >&2
  exit 1
fi

# 這些套件的目標目錄可能同時存放非 dotfiles 管理的內容，
# 使用 --no-folding 避免 stow 將整個上層目錄折疊為單一 symlink。
# 因為 --no-folding 是 stow 全域選項，需要將這些套件拆成獨立呼叫
#
# 判斷準則：只要套件的目標路徑或其上層目錄可能被 dotfiles 以外的程式寫入，
# 就必須列入，否則折疊後那些程式的檔案會全部落進 repo。
NO_FOLDING_PKGS=(claude codex antigravity herdr herdr-app herdr-core)

# AI CLI 套件：skills promote 與 shared skills 注入只對這些套件執行
AI_CLI_PKGS=(claude codex antigravity)

# 各 AI CLI 套件的 skills 目錄（相對於套件根目錄與 $HOME）
# 慣例為 .<pkg>/skills；antigravity（agy）用與 Antigravity App 共用的 ~/.gemini/config/skills
skills_rel() {
  case "$1" in
    antigravity) echo ".gemini/config/skills" ;;
    *)           echo ".$1/skills" ;;
  esac
}

# 檢查 $1 是否存在於後續參數列表中
in_list() {
  local needle="$1"
  shift
  local item
  for item in "$@"; do
    [[ "$item" == "$needle" ]] && return 0
  done
  return 1
}

# 將套件分為需要 --no-folding 與一般兩組
no_folding_args=()
normal_args=()
stow_flags=()

for arg in "${stow_args[@]}"; do
  if [[ "$arg" == -* ]]; then
    stow_flags+=("$arg")
    continue
  fi
  if [[ "$arg" == "shared" ]]; then
    echo "Error: 'shared' is not a stow package; it is the source for shared skills." >&2
    exit 1
  fi
  if in_list "$arg" "${NO_FOLDING_PKGS[@]}"; then
    no_folding_args+=("$arg")
  else
    normal_args+=("$arg")
  fi
done

# 本次呼叫中屬於 AI CLI 的套件（skills 相關處理只跑這些）
ai_cli_args=()
for arg in ${no_folding_args[@]+"${no_folding_args[@]}"}; do
  if in_list "$arg" "${AI_CLI_PKGS[@]}"; then
    ai_cli_args+=("$arg")
  fi
done

# 共用的基礎指令參數
base_cmd=(stow -d "$CHOSEN_CONFIG_DIR" -t "$HOME")
if [[ ${#IGNORE_ARGS[@]} -gt 0 ]]; then
  base_cmd+=("${IGNORE_ARGS[@]}")
fi

# 輔助函式：印出 debug 資訊
print_debug() {
  local label="$1"
  shift
  echo "[stow-wrap] $label: $*" >&2
}

if [[ $DEBUG -eq 1 ]]; then
  echo "[stow-wrap] Using ignore file: ${USED_IGNORE_FILE:-<none>}" >&2
  if [[ -n "$CHOSEN_CONFIG_DIR" && -d "$CHOSEN_CONFIG_DIR" ]]; then
    echo "[stow-wrap] chosen config dir: $CHOSEN_CONFIG_DIR" >&2
  fi
  if [[ ${#IGNORE_ARGS[@]} -gt 0 ]]; then
    echo "[stow-wrap] ignore patterns:" >&2
    for ia in "${IGNORE_ARGS[@]}"; do
      echo "  $ia" >&2
    done
  fi
  if [[ ${#no_folding_args[@]} -gt 0 ]]; then
    print_debug "no-folding packages" "${no_folding_args[*]}"
  fi
  if [[ ${#normal_args[@]} -gt 0 ]]; then
    print_debug "normal packages" "${normal_args[*]}"
  fi
fi

if [[ $LIST_IGNORE -eq 1 ]]; then
  if [[ ${#IGNORE_ARGS[@]} -eq 0 ]]; then
    echo "No ignore patterns loaded (no .stow-global-ignore found)."
  else
    echo "Loaded ignore patterns:"
    for ia in "${IGNORE_ARGS[@]}"; do
      echo "  ${ia#--ignore=}"
    done
  fi
  exit 0
fi

# 執行一般套件
# 注意：macOS 內建 bash 3.2 在 set -u 下展開空陣列會報 unbound variable，
# 因此使用 ${arr[@]+"${arr[@]}"} 的安全展開語法
if [[ ${#normal_args[@]} -gt 0 ]]; then
  normal_cmd=("${base_cmd[@]}" ${stow_flags[@]+"${stow_flags[@]}"} "${normal_args[@]}")
  if [[ $DEBUG -eq 1 ]]; then
    print_debug "normal command" "${normal_cmd[*]}"
  fi
  if [[ $DRY_RUN -eq 1 ]]; then
    printf '%s ' "${normal_cmd[@]}"
    printf '\n'
  else
    "${normal_cmd[@]}"
  fi
fi

# 拆除上次 promote 建的 skill 資料夾 symlink：stow 不認得這種絕對路徑 link，
# 會判定為衝突而中止。只拆指向 repo 內同名 skill 的 link，stow 後會再 promote。
if [[ ${#ai_cli_args[@]} -gt 0 ]]; then
  for arg in "${ai_cli_args[@]}"; do
    skills_src="$REPO_ROOT/config/$arg/$(skills_rel "$arg")"
    skills_dst="$HOME/$(skills_rel "$arg")"
    [[ -d "$skills_src" ]] || continue
    for skill_dir in "$skills_src"/*/; do
      [[ -d "$skill_dir" ]] || continue
      live="$skills_dst/$(basename "$skill_dir")"
      [[ -L "$live" ]] || continue
      target="$(readlink "$live")"
      [[ "${target%/}" == "${skill_dir%/}" ]] || continue
      if [[ $DEBUG -eq 1 ]]; then
        print_debug "demote skill folder symlink" "$arg/$(basename "$skill_dir")"
      fi
      if [[ $DRY_RUN -eq 1 ]]; then
        echo "rm $live"
      else
        rm "$live"
      fi
    done
  done
fi

# 執行需要 --no-folding 的套件（獨立呼叫以避免影響一般套件）
if [[ ${#no_folding_args[@]} -gt 0 ]]; then
  nf_cmd=("${base_cmd[@]}" --no-folding ${stow_flags[@]+"${stow_flags[@]}"} "${no_folding_args[@]}")
  if [[ $DEBUG -eq 1 ]]; then
    print_debug "no-folding command" "${nf_cmd[*]}"
  fi
  if [[ $DRY_RUN -eq 1 ]]; then
    printf '%s ' "${nf_cmd[@]}"
    printf '\n'
  else
    "${nf_cmd[@]}"
  fi
fi

# stow --no-folding 會把 skills 底下每個 skill 建成真實目錄＋檔案 symlink；
# 這裡將它們升級為資料夾層級 symlink（整個 skill 目錄直接指向 dotfiles）。
# 各套件的 skills 路徑見 skills_rel()：config/<pkg>/<rel> → ~/<rel>
if [[ ${#ai_cli_args[@]} -gt 0 ]]; then
  for arg in "${ai_cli_args[@]}"; do
    [[ "$arg" == -* ]] && continue
    skills_src="$REPO_ROOT/config/$arg/$(skills_rel "$arg")"
    skills_dst="$HOME/$(skills_rel "$arg")"
    [[ -d "$skills_src" ]] || continue
    for skill_dir in "$skills_src"/*/; do
      [[ -d "$skill_dir" ]] || continue
      skill_name="$(basename "$skill_dir")"
      live="$skills_dst/$skill_name"
      # 只處理 stow 建出的真實目錄，已是 symlink 者跳過
      if [[ -d "$live" && ! -L "$live" ]]; then
        if [[ $DEBUG -eq 1 ]]; then
          print_debug "promote skill to folder symlink" "$arg/$skill_name"
        fi
        if [[ $DRY_RUN -eq 1 ]]; then
          echo "rm -rf $live && ln -sf $skill_dir $live"
        else
          rm -rf "$live"
          ln -sf "$skill_dir" "$live"
        fi
      fi
    done
  done
fi

# 注入共享 skills：將 config/shared/skills/<skill> symlink 到每個 AI 工具的 skills 目錄
# 已存在的目標（含工具專屬 skill）優先，不會被覆蓋。
SHARED_SKILLS_DIR="$REPO_ROOT/config/shared/skills"
if [[ -d "$SHARED_SKILLS_DIR" && ${#ai_cli_args[@]} -gt 0 ]]; then
  for arg in "${ai_cli_args[@]}"; do
    [[ "$arg" == -* ]] && continue
    skills_dst="$HOME/$(skills_rel "$arg")"
    mkdir -p "$skills_dst"
    for shared_skill in "$SHARED_SKILLS_DIR"/*/; do
      [[ -d "$shared_skill" ]] || continue
      skill_name="$(basename "$shared_skill")"
      live="$skills_dst/$skill_name"
      if [[ -e "$live" || -L "$live" ]]; then
        if [[ $DEBUG -eq 1 ]]; then
          print_debug "skip shared skill (exists)" "$arg/$skill_name"
        fi
        continue
      fi
      if [[ $DEBUG -eq 1 ]]; then
        print_debug "link shared skill" "$arg/$skill_name"
      fi
      if [[ $DRY_RUN -eq 1 ]]; then
        echo "ln -sf $shared_skill $live"
      else
        ln -sf "$shared_skill" "$live"
      fi
    done
  done
fi

# Claude / agy 的 settings.json 與 Codex 的 config.toml 含機器專屬設定（plugins、MCP servers、專案信任）
# 無法整檔由 stow 管理，因此 stow 完成後自動同步：不存在則複製範本，存在則智慧合併
if [[ ${#no_folding_args[@]} -gt 0 ]]; then
  ai_sync_pkgs=()
  for arg in "${no_folding_args[@]}"; do
    case "$arg" in
      claude|codex|antigravity) ai_sync_pkgs+=("$arg") ;;
    esac
  done
  if [[ ${#ai_sync_pkgs[@]} -gt 0 ]]; then
    sync_cmd=("$REPO_ROOT/scripts/sync-ai-cli-settings.sh")
    [[ $DRY_RUN -eq 1 ]] && sync_cmd+=(--dry-run)
    [[ $DEBUG -eq 1 ]] && sync_cmd+=(--debug)
    sync_cmd+=("${ai_sync_pkgs[@]}")
    if [[ $DEBUG -eq 1 ]]; then
      print_debug "sync command" "${sync_cmd[*]}"
    fi
    "${sync_cmd[@]}"
  fi
fi
