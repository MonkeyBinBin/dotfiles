# 簡報與單頁

用 Claude Slides artifact 時，以它自己的檔案格式與限制為準；本檔只補構圖和工藝。

## 畫布

- 16:9 為 1920×1080，四邊留 128px（內容區 1664×824）
- 有頁尾帶時底部改留 160px；頁尾是一行 24px，貼齊 `bottom:64px`，放來源和頁碼
- 字級不小於 24px
- 社群圖：IG 直式 4:5 為 1080×1350，四邊留 56–64px，色塊與圖片可以出血。手機上約以 390px 寬顯示（縮成 0.36 倍），24px 只放編號等次要資訊；主角和每個要被讀到的名字至少 44px。渲染後縮到 390 寬再看一次，並轉灰階確認層級

## 字級

5 階，整份重複使用。實際級距依方向卡的語氣決定（principles.md「尺度與層級」），有 design system 時用它的字級表往上延伸。下表只是一份過去作品（q3-bento，戲劇性的語氣）的值，用來對照 1920 寬畫布上的大小感：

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

## 構圖

依內容的形狀選原型（principles.md「構圖」），一份簡報裡依每頁內容換原型，但字體、色彩、細節沿用同一張方向卡。簡報特有的注意事項：

- **宣言頁**（整頁只有一句主張）整份最多一兩頁，否則會失去份量
- **比較頁**的勝出者要用文字標明，不只靠顏色
- 連續幾頁用同一種原型時，換一下主角的位置或大小，避免翻頁時看起來一樣

## 中文排版

- 標題和導語手動 `<br>` 斷在語意處；寬度依「1 個中文字 ≈ 1 倍字級」估算
- 中英數混排時，數字和英文用品牌或方向卡的 display 或數字字體，中文用對應的中文字體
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
