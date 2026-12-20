# 簡報與單頁

用 Claude Slides artifact 時，以它自己的檔案格式與限制為準；本檔只補構圖和工藝。

## 畫布

- 16:9 為 1920×1080，四邊留 128px（內容區 1664×824）
- 有頁尾帶時底部改留 160px；頁尾是一行 24px，貼齊 `bottom:64px`，放來源和頁碼
- 字級不小於 24px

## 字級

固定 5 階，整份重複使用。下表是 warm-bento 驗證頁的值；有 design system 時用它的字級表往上延伸（brand.md 角色表），只參考這裡的級距比例：

| 角色 | 字級 | 字重 |
|---|---|---|
| 主角數字 | 280–320px | 700，字距 -0.05em，行高 0.82 |
| 標題 | 88–104px | 900 |
| 卡片數字 | 72–80px | 700 |
| 導語 | 32px | 400，行高 1.45 |
| 標籤、註記、頁尾 | 24px | 400–700 |

## 每頁一個論點

- 標題寫成結論句，例如寫「營收成長 40%」，不寫「營收概況」
- 清單改成表格、卡片列、大數字或引言
- 內容放不下就拆頁，不縮字

## 常用構圖

- **主張加證據**（hero + bento）：上半部是 eyebrow、標題和主角加導語，旁邊放品牌允許的主角圖像；下半部是一排 bento 卡片：一張主卡（約 1.75 份寬），其餘用分類色。圖像或主張所在的色帶壓在卡片上緣
- **宣言頁**：整頁只有一句主張和一個主角圖像，背景用強調色或深色，整份最多一兩頁
- **對比頁**：左右兩欄，用同一套卡片樣式，勝出的一欄用強調色並用文字標明，不只靠顏色

## 中文排版

- 標題和導語手動 `<br>` 斷在語意處；寬度依「1 個中文字 ≈ 1 倍字級」估算
- 中英數混排時，數字和英文用品牌的 display 或數字字體，中文用品牌中文字體；品牌沒指定時見 presets/warm-bento
- 全形標點不要落在行首

## 本機預覽

Slides 的 slide 檔只有 `<section>`。要用 `scripts/render.sh` 截圖，先包成完整 HTML：

```html
<!DOCTYPE html><html><head><meta charset="utf-8">
<link rel="stylesheet" href="（同一份 Google Fonts 連結）">
<link rel="stylesheet" href="project/deck.css">
<style>
html,body{margin:0}
section{position:relative;width:1920px;height:1080px;overflow:hidden}
x-shape{display:block}
aside{display:none}
</style></head><body>（slide 的 section）</body></html>
```

圖片的 `/_blob/…` 網址在本機讀不到，預覽時換成本機路徑。
