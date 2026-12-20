# Warm bento

沒有 design system 時的預設品牌。有 design system 時完全不用本資料夾的色彩、字體與素材風格。

變數值在 [tokens.css](tokens.css)；成品見 [references/q3-bento/](../../references/q3-bento/)（簡報）與 [references/tanuki-landing/](../../references/tanuki-landing/)（網頁）。

## 色彩

- 底色：帶暖的米白 `#F4F1EA`，第二層 `#EBE2D0`；深色區用墨色 `#16181D`
- 強調色：橘 `#E4501B`，整頁只亮一處（主角數字的符號、主 CTA、圖表最後一根柱子）
- 分類色：奶油黃、天空藍、薄荷綠、蜜桃，卡片上的文字用同色系最深色
- 深色模式：同一套色相換成低明度底色、高明度文字

## 字體

- 中文 Noto Sans TC，標題用 900
- 數字與英文 Space Grotesk 700，負字距

## 形狀

- 卡片圓角 32px，用色塊區分，不用粗框線
- 頂部 2px 墨色分隔線，卡片右上角編號

## 素材

- 霧面黏土 3D，主光在左上，柔和接觸陰影
- image-assets 的 `--style`：tokens.css 裡的 `--asset-style`
- 素材的底部壓在卡片上緣，做出前後疊層
