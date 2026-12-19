---
name: image-assets
description: 產圖素材：做簡報、頁面或視覺設計時，用 Codex／agy 的訂閱登入產生點陣圖，包括滿版背景和透明去背的裝飾元素（3D 物件、插圖、紋理、貼紙）。版面需要圖片來加強設計感，或使用者說「產圖」「生圖」「做張背景」「加裝飾圖」時使用。
---

# Image assets

用 `scripts/gen.sh` 產圖：它會在訂閱登入下呼叫 Codex（`$imagegen`，gpt-image-2）或 agy（Nano Banana），並驗證成品。預設先用 Codex，失敗時自動改用 agy。

## 兩種素材

| `--kind` | 用途 | 成品 |
|---|---|---|
| `bg` | 滿版背景、區塊底圖 | 不透明，裁成 `--ratio`（預設 16:9），留有放標題的安靜區域 |
| `deco` | 疊在版面上的裝飾：3D 物件、插圖、紋理碎片、貼紙、筆觸 | 透明背景、四周留白，在版面上自由縮放定位 |

圖表、icon、logo、任何要放文字的圖用 HTML／SVG 做：生成模型的文字和精確幾何都不可靠。

## 流程

1. **列素材清單**：每張圖寫用途、`kind`、比例、檔名。圖片放在產出物旁邊的 `assets/img/`，沿用專案既有的素材目錄時以既有的為準。一份簡報的圖控制在真正能加分的幾張；每張 Codex 約耗 30k tokens 的訂閱額度，耗時約 1 分鐘。
2. **定 style tokens**：一行寫清材質、配色（hex）、光源方向、渲染風格，例如 `soft-touch matte 3D, palette #8EC5FF #FFB37A #1E2230, key light top-left, studio render`。同一份產出的每張圖都帶同一行 `--style`，整組才會一致。
3. **產圖**：prompt（最後一個參數）只描述主體與構圖，透明、無文字、比例等限制 script 已經加上。

   ```sh
   ~/.claude/skills/image-assets/scripts/gen.sh --kind deco \
     --out assets/img/knot.png --style "$STYLE" "a glossy torus knot, three-quarter view"
   ```

   Bash timeout 設 `600000`（失敗再換 provider 時最多跑兩輪）。多張圖用 `run_in_background` 平行跑，一次最多 3 張；同一批的 `--out` 各不相同。
4. **驗收**：stdout 最後一行是 `OK … preview=<path>` 才算成功。用 Read 看每張的 preview：`deco` 是白底與深底並排的合成圖，檢查邊緣有沒有亮邊或殘留底色、主體有沒有被裁到；`bg` 檢查有沒有混進文字或雜物。不合格就改 prompt 再跑一次（加 `--force` 覆寫），同一張最多重跑 2 次，之後回報使用者。
5. **放進版面**：`bg` 用 `background-image` + `background-size: cover`，上面疊文字時加漸層遮罩確保對比；`deco` 用 `<img>` 絕對定位，可以出血到頁面邊緣、和文字區塊交疊，給 `alt=""`（純裝飾）。

## Provider

- **Codex**（預設）：平面、極簡、乾淨的設計素材感。透明圖的主體 alpha 常停在 253，`verify.py` 會正規化成 255，輸出裡的 `warn=alpha normalized` 是正常現象。
- **agy**（`--provider agy`）：寫實材質、攝影感、光影較重。非互動模式需要 `--dangerously-skip-permissions` 才能自己寫檔，所以 script 一律搭配 `--sandbox`，並在用完即丟的暫存目錄裡執行，驗證過的 PNG 才搬到 `--out`（Codex 也走同樣流程）。`agy usage` 可以查剩餘額度。

## 失敗處理

- `FAIL` 行附有 log 路徑，log 存在 `$TMPDIR/image-assets-<uid>/`；讀 log 判斷原因，不要用猜的。被 `verify.py` 拒絕的圖會移到同一個目錄，檔名含 `rejected`。
- 常見原因：訂閱額度用完（換 provider 或回報使用者）、未登入（請使用者執行 `! codex login` 或 `! agy login`）、`deco` 沒拿到真正的透明背景（prompt 裡有背景或場景描述時常發生，改寫成單一孤立物件）。
