# 網頁

適用於官網、landing page、活動頁、作品集、文件站首頁，以及 dashboard、表單等產品介面。

有 impeccable skill 時，UI 工藝與 audit 交給它，並把 taste.md 的偏好和 brand.md 的延伸規則寫進專案的 `DESIGN.md`。沒有時（例如 Codex、agy）照本檔做完整流程。

## 視窗與格線

- 同時設計兩個尺寸：桌機 1440×900、手機 390×844，兩個都要渲染自評
- 內容最大寬 1280px，左右留白：桌機 48px、手機 20px；桌機用 12 欄格線，間距 24px
- 一個區塊撐滿一屏或明確短於一屏，不讓區塊在折線處被切半

## 字級

用 `clamp()` 做流體字級，固定 5 階，整站重複使用：

| 角色 | 字級 |
|---|---|
| Hero 主張 | `clamp(56px, 9vw, 160px)`，字重 900，字距 -0.03em |
| 主角數字 | `clamp(96px, 16vw, 280px)`，display 字體 700 |
| 區塊標題 | `clamp(36px, 4.5vw, 72px)` |
| 卡片數字 | `clamp(40px, 4vw, 64px)` |
| 內文 | 18–20px，行高 1.6，每行 30–40 個中文字 |

大標題的每一行用 `<span style="white-space:nowrap">` 包住，用 `<br>` 斷在語意處；流體字級的上限要讓最長那行放得進欄寬（中文 1 字 ≈ 1 倍字級），否則中文會在詞中間斷行。

## 頁面結構

- **Hero**：比照簡報的「主張加證據」。巨大主張、一句導語、一個主要 CTA，加一個品牌允許的主角圖像（3D 物件、產品截圖、圖解或品牌色面），壓住下一區的上緣或出血到頁緣
- **Bento 證據區**：功能或數據用 bento grid（`grid-template-areas`），卡片大小有主從：一張大卡配數張小卡，不排成等寬三欄；分類用角色表的分類色，強調色只用在 CTA 和一個重點
- **節奏**：區塊背景在角色表的底色與第二層底色之間交替，整頁留一個深色或強調色的宣言區
- **頁尾**：資訊緊密，連結分組、版權、社群，字級 14–16px

## 產品介面

Dashboard、表單、設定頁這類介面，主角是使用者的任務，不是裝飾：

- 緊密偏好照用：一屏看完關鍵資訊
- 多色只用在分類標籤與圖表系列，不用 3D 素材
- 主要動作一次一個，用強調色

## 互動

- 卡片、按鈕、連結都要有 hover、`:focus-visible`、active 三種狀態；focus 外框清楚可見
- 主 CTA 每屏一個，用強調色；次要動作用描邊或文字按鈕
- 進場動畫：捲動進入時 rise + fade，依閱讀順序錯開，單一元素 ≤ 600ms；優先用 CSS scroll-driven animations，不支援時退回 IntersectionObserver
- `@media (prefers-reduced-motion: reduce)` 時關掉位移動畫

## 效能與可及性

- 圖片附 `width`／`height`，首屏以下 `loading="lazy"`；3D 素材用透明 WebP 或 PNG
- Google Fonts 加 `preconnect` 和 `display=swap`；中文字體只載需要的字重
- 語意標記：`header`、`main`、`section`、`footer`，標題層級連續；純裝飾圖 `alt=""`

## 網頁額外檢查

渲染自評時，除了 SKILL.md 的工藝清單，再檢查：

- 390px 寬沒有水平捲動，bento 收成單欄後主從順序合理
- Hero 主張在手機上仍是全頁最大的字，而且不超過三行
- 首屏看得到主張、導語和 CTA
- 每個有 class 的強調元素都自己設 `color`，不要靠繼承，否則會被 `.section p` 這類規則蓋掉（深色區的大數字曾因此變灰）
- 用 `scripts/render.sh` 分別截桌機和手機；要看整頁就把高度設大，例如 `1440x4000`
