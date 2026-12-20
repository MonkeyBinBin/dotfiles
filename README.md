# Dotfiles — GNU Stow 管理

使用 GNU Stow 管理個人設定檔，方便在不同機器上快速部署一致的開發環境。

## 套件總覽

| 套件          | 說明                                           | 安裝後的路徑                                      |
| ------------- | ---------------------------------------------- | ------------------------------------------------- |
| `zsh`         | Zsh shell 設定                                 | `~/.zshrc`、`~/zshrc.d/` → `config/zsh/zshrc.d/` |
| `tmux`        | tmux 終端多工器設定                            | `~/.tmux.conf`                                    |
| `ghostty`     | Ghostty 終端模擬器設定                         | `~/.config/ghostty/config`                        |
| `cmux`        | Cmux 終端機設定                                | `~/.config/cmux/`                                 |
| `herdr`       | Herdr 終端多工器設定（tmux 風格按鍵、gruvbox） | `~/.config/herdr/config.toml`                     |
| `herdr-app`   | Herdr app 介面（潛艇 layout、mods、快捷鍵與個人設定） | `~/.config/herdr-app/`（mods 為複製，見「Herdr app 介面」） |
| `claude`      | Claude Code 系統提示 + output styles + hooks 範本 + status line | `~/.claude/CLAUDE.md`、`~/.claude/output-styles/`、`~/.claude/statusline.sh` |
| `claude-mods` | Claude Code mods（hooks plugin：pane、band 等） | `~/.claude/mods/<mod>/` → 目錄 symlink |
| `codex`       | Codex CLI 系統提示 + 指令 rules + 權限設定範本 | `~/.codex/AGENTS.md`、`~/.codex/rules/dotfiles.rules` |
| `antigravity` | Antigravity CLI（`agy`）系統提示 + 權限設定範本 | `~/.gemini/AGENTS.md`；skills 注入 `~/.gemini/config/skills/` |
| `hammerspoon` | Hammerspoon macOS 自動化                       | `~/.hammerspoon/`                                 |
| `ripgrep`     | ripgrep 搜尋工具設定                           | `~/.ripgreprc`                                    |
| `git`         | 全域 git ignore（XDG 路徑，免設定 git config） | `~/.config/git/ignore`                            |
| `nvim`        | Neovim 設定（LazyVim + 香蕉黃 gruvbox、VS Code 風格按鍵） | `~/.config/nvim/` → 目錄 symlink |

> `config/shared/skills/` 為共享 skills 的單一來源，**不是 stow 套件**。`stow-wrap.sh` 部署 AI CLI 套件時會自動將其 symlink 到每個工具的 skills 目錄（`~/.<tool>/skills/`；agy 為 `~/.gemini/config/skills/`）。

---

## 全新電腦安裝步驟

### 1. 安裝必要工具

```bash
# Homebrew
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# GNU Stow
brew install stow

# CLI 增強工具
brew install eza bat htop fd fzf ripgrep zoxide jq direnv

# 開發工具（按需安裝）
brew install tmux pyenv neovim tree-sitter-cli
```

### 2. 安裝 nvm（Node Version Manager）

依照官方安裝腳本安裝：https://github.com/nvm-sh/nvm?tab=readme-ov-file#install--update-script

### 3. 安裝 Oh-My-Zsh 與 plugins

```bash
# Oh-My-Zsh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

# 第三方 plugins
git clone https://github.com/zsh-users/zsh-syntax-highlighting.git \
  ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting

git clone https://github.com/zsh-users/zsh-autosuggestions.git \
  ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions

git clone https://github.com/jeffreytse/zsh-vi-mode.git \
  ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-vi-mode

# Powerlevel10k 主題
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git \
  ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k
```

> 其餘 plugins（`git`、`macos`、`sudo`、`extract`、`colored-man-pages`、`command-not-found`）為 Oh-My-Zsh 內建。`zsh-vi-mode` 已啟用系統剪貼簿整合（`ZVM_SYSTEM_CLIPBOARD_ENABLED=true`）。

### 4. 安裝 fzf-git 整合（選用）

```bash
git clone https://github.com/junegunn/fzf-git.sh.git ~/fzf-git.sh
```

### 5. 安裝 Nerd Font

```bash
brew install --cask font-jetbrains-mono-nerd-font
```

### 6. macOS 系統設定

```bash
# 關閉長按字元選單，改為按住重複輸入（vim 操作必要）
defaults write -g ApplePressAndHoldEnabled -bool false
```

> 需登出再登入或重新啟動 app 才會生效。

### 7. Clone 並部署

```bash
git clone <此 repo 的 URL> ~/dotfiles
cd ~/dotfiles

# 備份現有設定檔
mkdir -p ~/.dotfiles-backup
for f in ~/.zshrc ~/.tmux.conf ~/.ripgreprc \
         ~/.config/ghostty/config ~/.config/cmux/cmux.json \
         ~/.claude/CLAUDE.md ~/.codex/AGENTS.md ~/.gemini/AGENTS.md \
         ~/.hammerspoon/init.lua; do
  # 用 cp -L 解引用 symlink，確保備份的是實體內容
  [ -e "$f" ] && mkdir -p ~/.dotfiles-backup/"$(dirname "${f#$HOME/}")" \
    && cp -L "$f" ~/.dotfiles-backup/"${f#$HOME/}" \
    && rm "$f"
done

# 部署所有套件
chmod +x scripts/stow-wrap.sh
for pkg in zsh tmux ghostty cmux herdr claude claude-mods codex antigravity hammerspoon ripgrep git nvim; do
  ./scripts/stow-wrap.sh "$pkg"
done

# 有裝 Herdr app 才需要：stow herdr-app 並複製 mods（需要 node、rsync）
./scripts/herdr-sub/install.sh
```

> 若 Herdr app 已經啟動過，stow 會因 `keys.json`、`settings.json` 已存在而衝突，處理方式見「Herdr app 介面」。

### 8. 設定 Powerlevel10k

```bash
p10k configure
```

> `~/.p10k.zsh` 由 p10k 精靈產生，不納入版控。專案中的 `36-p10k-theme.zsh` 會自動覆寫 Gruvbox 色彩主題。

### 9. 設定 AI CLI 工具的 cmux 通知

Codex 的 `hooks.json` 已由 stow 部署，按以下步驟完成設定：

- **Codex CLI**：在 `~/.codex/config.toml` 啟用 feature flag：
  ```toml
  [features]
  codex_hooks = true
  ```
- **Claude Code**：執行 `./scripts/stow-wrap.sh claude` 時，`stow-wrap` 會自動呼叫 `scripts/sync-ai-cli-settings.sh`：
  - `~/.<tool>/settings.json` 不存在 → 直接複製 `.example` 範本
  - 已存在 → 用 `jq` 智慧合併：`permissions.allow`/`ask`/`deny` 取聯集去重；`hooks` 以 command 字串為鍵冪等附加；`env` 同 key 以範本為準。`plugins`、`mcpServers` 等使用者自訂內容完全保留
  - 從範本拿掉的權限規則要同時加進 `scripts/lib/retired-permissions.json`（依套件分組），sync 會先從 live 檔扣掉再合併；不列進去的話，聯集會讓舊規則一直留在已同步過的機器上。清單只做完全比對，範本仍有的條目不受影響
  - 合併前會建立 `settings.json.bak.YYYYMMDD-HHMMSS` 備份；結果與原檔相同時不寫入
- **Codex CLI 權限**：執行 `./scripts/stow-wrap.sh codex` 時同樣會呼叫 sync，對象是 `~/.codex/config.toml`：
  - `config.toml.example` 列出的頂層 key（`approval_policy`、`approvals_reviewer`、`default_permissions`）與 `[permissions.<profile>]` 表格以範本為準覆蓋，其餘內容（專案信任、MCP、cmux hooks、desktop 狀態）原樣保留
  - 因 `default_permissions` 不能與舊機制並存，合併時會移除 `sandbox_mode` 與 `[sandbox_workspace_write]`
  - 由 `scripts/lib/merge-codex-config.py` 執行（需 `python3`），合併後會重新解析並確認非管理內容未變動
  - 指令規則 `~/.codex/rules/dotfiles.rules` 由 stow 部署，對應 Claude 的 `ask`/`deny`。Codex 會把「永遠允許」的核准寫進 `default.rules`，該檔不納入 dotfiles
- **Antigravity CLI（`agy`）權限**：執行 `./scripts/stow-wrap.sh antigravity` 時同樣會呼叫 sync，對象是 `~/.gemini/antigravity-cli/settings.json`：
  - 與 Claude 共用 `merge-settings.jq`：`permissions.allow`/`ask`/`deny` 取聯集去重，`retired-permissions.json` 的 `antigravity` 清單同樣會先扣除；`colorScheme`、`showFeedbackSurvey` 只在初次複製時寫入，之後以本機為準。`trustedWorkspaces`、`gcp`、`model` 等機器或帳號專屬內容原樣保留
  - 規則格式為 `action(target)`，`command(...)` 預設逐字比對指令前綴（word-by-word），需要萬用字元時改用 `regex:`；範本已依此改寫 Claude 的 glob 規則。`regex:` 為每個以空白分隔的 token 各自錨定、整體仍做前綴比對（文件只在 App 段落寫明，agy 1.6.1 已實測：`git push -f origin main`、`git push origin +main`、`git push origin main --force` 皆被 deny 擋下）。regex 會先按空白切成逐 token 的 regex，群組內不能有空白（`(\S+ ){0,2}` 這種寫法會整條失效），不同參數位置要分開寫成多條；`$` 錨點有效。auto mode 下 ask 規則仍會跳確認
  - allow `read_file(~/.gitconfig.d)`：`~/.gitconfig` 以 `includeIf` 載入該目錄的身分設定，sandbox 預設讀不到，git 指令會在載入設定時以 exit 128 失敗
  - `git push` 維持 allow（與 Claude 一致），force push 用三條 deny 涵蓋 `--force*`、`-f`／`-uf` 類短旗標與 `+refspec` 出現在第 1～3 個參數的寫法；更後面的位置不保證擋得到
  - `read_file(...)` 可用絕對路徑或相對 workspace root 的路徑（啟用 terminal sandbox 時文件建議用絕對路徑）；文件未說明 `~` 是否展開，因此範本寫 `~/`，sync 時展開為當台機器的 `$HOME`。`read_file(.env)` 只涵蓋 workspace root 的 `.env`。新建檔案權限設為 `600`（與 agy 自建時相同）
  - 無法對應的 Claude 規則：`* --version`／`* --help`（agy 沒有中段 glob）、`curl … | sh`（文件未說明 pipeline 各段是否分別比對 deny）、`> /dev/*`（changelog 提到已放寬重導向檢查，`command(echo)` 可能放行 `echo … > file`）、`Read(.env.*)`／`Read(*.env)`／`Read(**/*.pem)` 類 glob（文件未支援；agy 內建會保護 `.env` 等敏感路徑）。`mcp__pencil` 刻意不放：pencil MCP 未設定在 agy，MCP 屬機器專屬設定
  - 登入憑證存在 OS keyring（`agy login`），keyring 無法使用時改存 agy 自己的私有檔案，皆不納入 dotfiles；在 agy 裡「永遠允許」的選擇會寫回本機 `settings.json`，不會回流到範本

> Claude Code／agy 的 `settings.json` 與 Codex 的 `config.toml` 含機器專屬設定，無法整檔由 stow 管理，故改採「不存在則複製、已存在則合併」策略。`jq` 為必要相依（`brew install jq`）。可用 `--dry-run` 預覽合併動作。

### 10. 建立機器專屬設定（選用）

```bash
cp ~/dotfiles/config/zsh/zshrc.d/90-local.zsh.example ~/dotfiles/config/zsh/zshrc.d/90-local.zsh
```

編輯 `90-local.zsh` 加入機器專屬的 PATH、環境變數或 secrets 來源。`~/zshrc.d/` 是指向 `config/zsh/zshrc.d/` 的 symlink，因此直接在 dotfiles 內操作即可。此檔案已加入 `.gitignore`，不會被提交。

> 敏感資訊（API key、token）建議放在 `~/.secrets`，並在 `90-local.zsh` 中 source 它。

### 11. 驗證安裝

```bash
exec zsh
ls -la ~/.zshrc ~/.tmux.conf
alias
which fzf eza
```

---

## stow-wrap.sh 使用說明

```bash
./scripts/stow-wrap.sh zsh            # 部署套件
./scripts/stow-wrap.sh --dry-run zsh   # 預覽模式
./scripts/stow-wrap.sh --debug zsh     # 除錯模式
./scripts/stow-wrap.sh --list-ignore   # 列出忽略規則
./scripts/stow-wrap.sh -D zsh          # 移除套件 symlink
```

> `claude`、`codex`、`antigravity`、`herdr`、`herdr-app`、`herdr-core` 套件會自動以 `--no-folding` 模式部署（腳本內的 `NO_FOLDING_PKGS`），避免將目標目錄折疊為單一 symlink，確保非 dotfiles 管理的檔案不受影響。多套件混合執行時會自動拆分為獨立呼叫。
>
> 部署完成後，`config/shared/skills/` 內的共享 skills 會自動 symlink 至各 AI CLI 工具的 `~/.<tool>/skills/`（腳本內的 `AI_CLI_PKGS`，目前為 `claude`、`codex`、`antigravity`；路徑由 `skills_rel()` 決定）；工具專屬 skill 優先，不會被覆蓋。`bin` 雖同為 no-folding 套件但不參與 skills 注入。`shared` 不是合法的套件名稱，傳入會直接報錯。

### `--no-folding` 為什麼必要

stow 預設會做 directory folding：若目標目錄在 `$HOME` 尚不存在，stow 不會逐檔建 symlink，而是直接把整個目錄做成一個指向 repo 的 symlink。之後任何寫入該目錄的檔案都會實際落在 dotfiles repo 內。

實際案例：曾有一個 `bin` 套件（放 `cmux-notify`）對應 `~/.local/bin/`，但 `~/.local/` 同時是 uv、Claude Code installer 等工具的安裝位置。`~/.local` 被折疊成 `~/.local -> dotfiles/config/bin/.local` 後，這些工具安裝的內容累積到 1.5 GB 全部落在 repo 內。該套件已隨 `cmux-notify` 一併移除，但教訓保留於此。

判斷準則：**只要套件的目標路徑或其上層目錄可能被 dotfiles 以外的程式寫入，就要加進 `NO_FOLDING_PKGS`。**

例外：`nvim` 刻意保留 folding，`~/.config/nvim` 整個指向 repo。寫入其中的只有 Neovim 自身產物——`lazy-lock.json`、`lazyvim.json`（應納入版控）與 `spell/`（`.spl` 已 gitignore）；外掛與 LSP 安裝在 `~/.local/share/nvim`，不受影響。

> 同理，`.gitignore` 不要使用 `*.local` 這類樣式 —— gitignore 的 `*` 可匹配零字元，會連名為 `.local` 的目錄整棵樹一起忽略，使上述污染在 `git status` 完全隱形。

## Zsh 設定架構

```
~/.zshrc                    ← Stow symlink，最小化 loader
├── direnv 預載              ← 在 instant prompt 前完成首次 .envrc 載入，避免 p10k 警告
├── p10k instant prompt     ← 最頂端載入，確保 prompt 即時顯示
└── source zshrc.d/*.zsh    ← 依檔名順序載入以下模組
    ├── 00-paths.zsh        ← PATH 設定（$HOME/bin、$HOME/.local/bin）
    ├── 01-env.zsh          ← 環境變數（Powerline、NVM、Pyenv、ripgrep）
    ├── 02-omz.zsh          ← Oh-My-Zsh 框架、主題、plugins
    ├── 10-functions.zsh    ← 載入 functions.d/*.sh 輔助函式
    ├── 20-aliases.zsh      ← 條件式別名（htop、bat、eza、tmux）與 install-agent-cli（claude／codex／agy／opencode）
    ├── 30-fzf.zsh          ← FZF 模糊搜尋（色彩、fd、preview、rfv）
    ├── 31-zoxide.zsh       ← Zoxide 智慧目錄跳轉
    ├── 32-direnv.zsh       ← direnv 目錄式環境變數自動載入（須先 brew install direnv）
    ├── 35-p10k.zsh         ← 載入 ~/.p10k.zsh（各機器獨立）
    ├── 36-p10k-theme.zsh   ← Gruvbox 色彩主題覆寫
    └── 90-local.zsh        ← 機器專屬設定（不納入版控）
```

每個模組使用 guard 變數（不 export）防止同一 shell 內重複載入，不會影響 tmux 等子 shell 的初始化。

## AI CLI 工具管理

### 系統提示

各工具各自維護獨立的系統提示檔，皆透過 stow 管理：`~/.claude/CLAUDE.md`、`~/.codex/AGENTS.md`、`~/.gemini/AGENTS.md`（agy）。內容大致相同，可依不同 LLM 特性分別微調。

agy 會把 `~/.gemini/AGENTS.md`、`~/.gemini/GEMINI.md`、`~/.gemini/config/AGENTS.md`、`~/.gemini/config/GEMINI.md` 全部疊加進 prompt，因此只維護 `~/.gemini/AGENTS.md` 一份，其餘不要再放副本。Gemini CLI 預設讀的是 `GEMINI.md`，不受影響。

### Skills（共享技能）

`config/shared/skills/` 是所有 AI CLI 工具共用 skills 的唯一來源。部署時 `stow-wrap.sh` 自動將每個 skill 目錄 symlink 到各工具的 `~/.<tool>/skills/<skill>`，無需手動同步。

若特定工具需要專屬 skill，將其放入 `config/<tool>/.<tool>/skills/<skill>/`（agy 為 `config/antigravity/.gemini/config/skills/<skill>/`）；該目錄下的 skill 由既有 promote 流程優先處理，不會被共享版本覆蓋。

新增 / 修改共享 skill 只需操作 `config/shared/skills/`，重新執行 `./scripts/stow-wrap.sh <AI 工具套件>` 即可生效。

### cmux 通知 Hooks

**由 cmux 自行處理，dotfiles 不再維護通知腳本。**

| 工具        | 安裝方式                                       | 產生的檔案                              |
| ----------- | ---------------------------------------------- | --------------------------------------- |
| Claude Code | cmux Claude wrapper 自動注入，無須設定         | 無（wrapper 動態注入）                  |
| 其他 agent  | `cmux hooks setup <agent>`                     | 各 agent 自己的 hook 檔（cmux 管理）    |

Claude Code 只要 cmux 設定中 `automation.claudeCodeIntegration` 為 `true` 即生效：cmux 用
wrapper 包住 `claude` 執行檔（PATH 最前面的 `cmux-cli-shims/`），啟動時動態注入自己的 hooks，
提供 running/idle/needsInput 狀態、Feed 審批、session restore 與 `PushNotification` 橋接。

其他 agent（`codex`、`opencode`、`gemini` 等）用 `cmux hooks setup` 安裝，cmux 會寫入該 agent
自己的設定檔（Codex 為 `~/.codex/hooks.json` 與 `config.toml`）。**這些檔案由 cmux 管理，不納入
dotfiles**——否則 cmux 更新格式時 repo 內的手寫版本會悄悄失效。

> 歷史：先前由 dotfiles 維護一支 `cmux-notify` 腳本供各工具呼叫，因 cmux 變更 socket 路徑
> （`/tmp/cmux.sock` → `~/.local/state/cmux/cmux-<uid>.sock`）而靜默失效。既然 cmux 已內建整合，
> 該腳本與其所屬的 `bin` 套件已一併移除。細節見 `cmux docs agents`。

#### Claude Code status line（`statusline.sh`）

`claude` 套件含 `~/.claude/statusline.sh`（stow symlink），以清楚易讀為主，不走遊戲風格。
`settings.json.example` 的 `statusLine` 指向它，`merge-settings.jq` 會以範本覆蓋本機 `statusLine`。

- 第一行：model + effort、fast mode、目錄 / 分支 / 增刪行數 / PR、context 用量、session 時長
- 第二行：帳號用量限額 `5h` / `7d`（附重置時刻與倒數）與 `spend`（spend limit，僅 gateway）
- 長條與百分比顯示已用量，70% 轉琥珀色、90% 轉紅色；每行依 `COLUMNS` 以段為單位自動換行
- `refreshInterval: 2`：調整視窗寬度不會觸發 status line 更新，靠每 2 秒重跑讓換行跟上新寬度
- 全部資料取自 stdin JSON，不讀 credentials、不連網；turn、token、變更檔數交給 `slime-band`，不重複顯示
- 停用：刪除 `~/.claude/settings.json` 的 `statusLine`，並從 `settings.json.example` 移除，否則下次 `stow-wrap.sh claude` 會加回

#### Claude Code Telegram 完成通知（`cc-notify.sh`）

`claude` 套件另含 `~/.config/claude/cc-notify.sh`（由 stow 部署為 symlink），在 Claude Code
「工作真正完成」時發一則 Telegram 訊息。完成的判定依據 `Stop` hook payload 的 `background_tasks`
與 `session_crons`：主對話停下且沒有在等自己啟動的背景 shell、subagent、monitor、workflow 或排程喚醒，
才視為完成；另加 `CC_NOTIFY_IDLE_WINDOW` 秒的 trailing-edge debounce，期間有新 prompt 就取消，
讓快速回覆的 checkpoint collapse 成單一通知。相關 hooks（`UserPromptSubmit`/`SubagentStart`/`Stop`）
已寫入 `settings.json.example`，由 sync 合併（合併只取聯集，移除舊 hook 需手動刪 live 設定）。

設定：複製 `~/.config/claude/telegram.env.example` 為 `telegram.env` 並填入 `TELEGRAM_BOT_TOKEN`、
`TELEGRAM_CHAT_ID`（此檔含 secret，不納入版控）；可選用 `CC_NOTIFY_IDLE_WINDOW`（預設 25s）、
`CC_NOTIFY_MIN_SECONDS`（預設 10s，整個工作短於此不通知）與 `CC_NOTIFY_DEBUG=1`（hook 輸入寫入
`/tmp/claude-cc-debug.log`）。未設定 `telegram.env` 時腳本靜默略過。

#### Claude Code Output Styles

`claude` 套件含 `config/claude/.claude/output-styles/`，由 stow 以 `--no-folding` 逐檔 symlink
到 `~/.claude/output-styles/`，因此 Claude Code 自己在該目錄產生的 style 不受影響。目前收錄：

| Style  | 用途                                                                     |
| ------ | ------------------------------------------------------------------------ |
| `eli5` | 極簡回覆，只講做了什麼、成不成功、下一步做什麼                           |
| `ste`  | 受控技術語言（ASD-STE100 Issue 9 紀律）：單一詞義、短句、主動語態、零歧義 |

新增 style：在 `config/claude/.claude/output-styles/` 放入 `<name>.md`（frontmatter 需含
`name`、`description`），再跑 `./scripts/stow-wrap.sh claude`。切換用 `/output-style`。

#### Claude Code Mods

`claude-mods` 套件收錄 `config/claude-mods/.claude/mods/<mod>/`，由 `CLAUDE_CODE_PLUGIN_DIRS`
（`config/zsh/zshrc.d/01-env.zsh` export）載入。不放在 `settings.json` 的 `env`，因為那裡會蓋掉 shell
的值。一般終端機載入 `rpg-hud`、`rpg-battle`、`rpg-prompt`、`rpg-quest`、`rpg-spinner`、`slime-band`、
`skill-bar`；在 Herdr app 裡（有 `HC_TERMINAL_ID`）只載入搭配潛艇介面的 `helm-bridge`、`helm-spinner`。Herdr 的 `programs.json`
以 `zsh -ic` 啟動 Claude，才會走到這段分支。

桌面 app 不經過 zsh 直接啟動 engine，`CLAUDE_CODE_PLUGIN_DIRS` 傳不進去，所以桌面佈景 `pixel-fireflies`
改由本機 marketplace 安裝：`config/claude-mods/.claude/mods/.claude-plugin/marketplace.json`
（`claude-mods-local`，`source` 為相對路徑，直接讀 repo 內的資料夾）。初次設定：

```bash
claude plugin marketplace add ~/dotfiles/config/claude-mods/.claude/mods
claude plugin install pixel-fireflies@claude-mods-local --scope user
```

user scope 會讓它在所有 session 載入，但 `Backdrop` 只在 `desktop` surface 繪製，終端機本來也不畫 theme，
因此只有桌面看得到。安裝後執行的是 `~/.claude/plugins/cache/claude-mods-local/` 的副本，改檔要先調高
`plugin.json` 的 `version` 再跑 `claude plugin update pixel-fireflies@claude-mods-local --scope user`；
桌面偵測到 `installed_plugins.json` 變更會自動 reload 開著的 session，不必重開。若專案用過 `/custom-theme`，
內建的 theme-examples 每次 reload 都會重套它的主題蓋掉這個佈景，先在該專案跑 `/custom-theme off`。佈景偶爾仍會在切換 session 後消失，所以 mod 每回合開始時（其他 plugin 處理完後）會重套一次，送出下一則訊息就會回來；也因此 `/custom-theme` 選的主題只會維持到下一回合。

`pixel-fireflies` 的背景由 `tools/bake.mjs` 從 [pixelfx](https://github.com/patch-gg/pixelfx)（MIT）的
`weather/fireflies` 烘成 `hooks/scene.ts`：桌面 scene 會濾掉 raster 且上限 131072 字元，逐格輸出遠超上限，
所以只取 pixelfx 的螢火蟲路徑、閃爍節奏、sprite 與一張靜態草地，動畫交給 SVG 內的 CSS keyframes。色系在
`hooks/palette.ts`，以 plugin-authoring skill 附的 `make-colors.js` 產生（只做 dark）。

`helm-bridge` 把 session 的狀態寫成 terminal label（`cc.sos`、`cc.op`、`cc.o2`、`cc.fuel`、`cc.hull`），由 `sub` mod 在 pane header 以 pixelfx 圖示與艦長日誌顯示。`helm-spinner` 把 spinner 換成 3 行 Braille 潛艇與聲波、計時和狀態膠囊（潛艇由 `helm-spinner/tools/bake-icons.py` 烘成 Braille），回合結束行是結束狀態圖示與數據膠囊。Herdr 內的 Claude Code 畫不出 Image，也不適合在終端機放小圖，精緻素材都放在 Herdr 介面（`scripts/herdr-sub/fx/sub/helm-*.js`）。

此套件**刻意不用** `--no-folding`：plugin loader 讀 `hooks/hooks.json` 時不跟隨 symlink，且 module
realpath 落在 plugin 目錄外會被判為 path traversal，逐檔 symlink 會讓 mod 整個載入失敗。folding 後
`~/.claude/mods/<mod>` 是指向 repo 的目錄 symlink，engine 產生的 `.claude-plugin/types/` 會寫進 repo
（已 gitignore）。

新增 mod：在 `config/claude-mods/.claude/mods/` 建目錄、把路徑加進 `01-env.zsh` 的
`CLAUDE_CODE_PLUGIN_DIRS`，再跑 `./scripts/stow-wrap.sh claude claude-mods`。驗證用
`claude plugin validate ~/.claude/mods/<mod>` 與 `claude plugin test ~/.claude/mods/<mod>`。

### 設定檔策略

各工具的設定檔（`config.toml`、`settings.json`、`config.json`）包含機器專屬內容，不納入版控，各機器獨立維護。

例外：Herdr app 的 `keys.json`、`settings.json`、`programs.json` 只有快捷鍵與個人偏好，由 `herdr-app` 套件管理。在 app 裡改設定會直接寫回 repo，`git status` 會顯示變更。

## Herdr app 介面

`herdr-app` 套件是 Herdr app 的 `sub` 潛艇介面。Herdr app 與 `herdr` 套件設定的 CLI Herdr 是兩套獨立的服務，互相看不到對方的 agent。

```bash
./scripts/herdr-sub/install.sh            # 部署：stow + 複製 mods；改完 mod 後也跑這支
node scripts/herdr-sub/dev-watch.mjs      # 開發時持續同步到 app
node scripts/herdr-sub/bake.mjs [名稱]     # 從 scripts/herdr-sub/fx/ 重新產生素材
herdr-app check ~/.config/herdr-app/mods/<mod>   # 檢查 mod（只跑初次 render，仍要在 app 裡實測）
```

| 來源 | 說明 |
| ---- | ---- |
| `config/herdr-app/.config/herdr-app/` | layouts、themes、fonts、`keys.json` 等由 stow 連結 |
| `config/herdr-app/.config/herdr-app/mods/` | `sub*` mods；`install.sh` 用 rsync 複製，因為 Herdr 不會透過 symlink 載入 mod 的圖片 |
| `config/herdr-app/kit/` | 共用元件的來源；`install.sh` 會複製到每個 `sub*` mod 的 `kit/`（已 gitignore），不要改 mod 裡的副本 |
| `scripts/herdr-sub/` | 安裝、開發與素材產生工具 |

快捷鍵定義在 `keys.json`，在 app 裡按 `cmd+/` 可查看目前生效的清單。

子代理顯示為主代理的僚艇（sea 標籤內的小魚雷、deck 的小 pip、pane header 的 `N ESCORT`），來源有兩種：`hc run` 啟動的終端機直接讀 `terminals()`，可點開 periscope；Claude Code 的 in-process 子代理不是終端機，由 `claude` 套件的 `herdr-subagents.sh` hook 寫成終端機 label（`cc.sub.<agent_id>`），只有類型與時間，看不到畫面。

注意事項：

- **stow 衝突**：Herdr 會在 `keys.json`、`settings.json` 不存在時立刻重建。已啟動過的機器要先結束 Herdr、備份並移除這兩個檔案，再跑 `install.sh`。
- **直接改 repo 內的設定檔不會即時重載**：Herdr 只監看自己的目錄。跑 `dev-watch.mjs`，或對 `~/.config/herdr-app` 裡的連結執行 `touch -h`。
- **背景圖要重開 app 才會更新**：layout 的 `background` 圖片會被快取，mod 內的圖片則會即時更新。
- **clone 的 mod 不會跟著更新**：`sub-menu`、`sub-new-menu`、`sub-tabs`、`sub-files`、`sub-changes`、`sub-worktree` 複製自內建 mod，版本記在各自 `mod.json` 的 `cloned_from`。

## 多機同步：移除不會自動傳播

`git pull` 只更新 repo 內的檔案，**無法撤銷既有部署**。從 repo 刪除一個檔案後，其他機器上仍會留下：

- stow 建立的 symlink（pull 後變成 broken symlink）
- `sync-ai-cli-settings.sh` 合併進 live `~/.claude/settings.json` 的項目（該腳本只增不減）；Codex 的權限 profile 若改名，舊 profile 也會留在 `~/.codex/config.toml`
- 各工具自己快取的狀態（例如 Codex 的 `[hooks.state]` trusted hash）

因此凡是「下架」性質的變更，都在 `scripts/` 下附一支 `migrate-<YYYYMMDD>-<描述>.sh`，記錄該次變更需要在其他機器上執行的清理步驟。慣例：

- 支援 `--dry-run`，預覽時不得寫入任何檔案
- 冪等：在已清理或全新的機器上執行應為 no-op
- 修改前先備份（`cp -p` 保留權限），並在輸出中告知備份路徑
- 需要大量資料搬移或有風險的操作只偵測並提示，不自動執行
- 所有機器都清理完成後即可刪除該腳本，需要時從 git 歷史取回

> 若尚未 pull，優先在 pull **之前**執行 `./scripts/stow-wrap.sh -D <套件>` 解除部署——套件目錄一旦被 pull 刪除，`stow -D` 就無法再運作。

## 新增套件

1. 在 `config/` 下建立新目錄，結構反映 `$HOME` 下的相對路徑
2. 將設定檔放入對應位置
3. 若目標路徑或其上層目錄可能被 dotfiles 以外的程式寫入，將套件名加入 `scripts/stow-wrap.sh` 的 `NO_FOLDING_PKGS`（原因見上方「`--no-folding` 為什麼必要」）
4. 執行 `./scripts/stow-wrap.sh <套件名>` 部署
5. 部署後確認目標目錄本身仍是真實目錄而非 symlink：`ls -ld ~/<目標目錄>`
6. 更新此 README 的套件總覽表格
