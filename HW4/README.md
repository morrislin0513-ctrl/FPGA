# HW4：影像顯示控制器 (Showing three different color's square at different area by using VGA)

## 1. 需求規格 (Specification)

### 基本題功能
* **標準 VGA 工業時序產生 (`640×480 @ 60Hz`)**：將板載 100MHz 系統主時脈除頻為 `25MHz` 像素時脈（Pixel Clock），精準產生符合 VESA 標準的水平同步訊號（`H` / `HSYNC`）與垂直同步訊號（`V` / `VSYNC`）。
* **雙層座標掃描計數**：透過水平像素計數器（`h_cnt`：`0 ~ 799`）與垂直掃描線計數器（`v_cnt`：`0 ~ 524`），建立完整的二維螢幕座標系統 `(horizontal, vertical)`。
* **多圖層幾何圖塊渲染**：在有效顯示區域（`640×480`）內，根據即時掃描座標分別控制紅（`red[3:0]`）、綠（`green[3:0]`）、藍（`blue[3:0]`）三通道 4-bit 色階輸出，繪製出三個不同位置與尺寸的矩形色塊。
---
## 2. 系統分析與架構拆解 (Breakdown)

依照 Top-Down 設計方法，將頂層模組 `gg` 從「系統輸入」到「VGA 類比介面輸出」拆解為四個核心功能子模組：

```mermaid
flowchart TD
    Top["VGA 640×480 @ 60Hz 顯示控制器 (Top: gg)"]

    Top --> Div["時脈除頻模組"]
    Top --> Cnt["雙層掃描計數"]
    Top --> Sync["同步與消隱控制"]
    Top --> Render["像素著色引擎"]

    Div --> D1["100M -> 25MHz"]
    Cnt --> C1["h_cnt"]
    Cnt --> C2["v_cnt"]
    Sync --> S1["H/V Sync"]
    Sync --> S2["video_on"]
    Render --> R1["Red"]
    Render --> R2["Green"]
    Render --> R3["Blue"]
```

### I/O 埠、硬體方塊圖與實體腳位配置 (Block Diagram & XDC Pinout)

```mermaid
flowchart LR
    subgraph Inputs ["輸入訊號 (Inputs)"]
        direction TB
        clk["i_clk (Pin Y9)"]
        rst["i_rst (Pin M15)"]
    end

    subgraph Core ["entity: gg"]
        direction TB
        logic["[25MHz Div] -> [H/V Cnt] -> [RGB Render]<br/>參數: 640x480 @ 60Hz (800 x 525 total)"]
    end

    subgraph Outputs ["輸出訊號 (Outputs)"]
        direction TB
        hsync["H (Pin V4, HSYNC)"]
        vsync["V (Pin U6, VSYNC)"]
        red["red[3:0] (4-bit)"]
        green["green[3:0] (4-bit)"]
        blue["blue[3:0] (4-bit)"]
    end

    clk --> Core
    rst --> Core
    Core --> hsync
    Core --> vsync
    Core --> red
    Core --> green
    Core --> blue
```

### VGA 掃描狀態機與時序規格 (FSM)

```mermaid
stateDiagram-v2
    [*] --> Active : i_rst = '1' (h_cnt=0, v_cnt=0)

    state "1. Active Display (有效顯示區)<br/>H: 0 ~ 639 | V: 0 ~ 479<br/>video_on = true (H='1', V='1')<br/>輸出 RGB 圖像資料" as Active
    state "2. Front Porch (前肩消隱區)<br/>H: 640 ~ 655 | V: 480 ~ 489<br/>video_on = false (H='1', V='1')<br/>強制輸出全黑 (0000)" as FP
    state "3. Sync Pulse (同步脈衝區)<br/>H: 656 ~ 751 | V: 490 ~ 491<br/>video_on = false (H='0' 或 V='0')<br/>通知螢幕換行 / 換頁" as Sync
    state "4. Back Porch (後肩消隱區)<br/>H: 752 ~ 799 | V: 492 ~ 524<br/>video_on = false (H='1', V='1')<br/>準備回到下一行/下一幀起點" as BP

    Active --> FP : 計滿 640 / 480
    FP --> Sync : 計滿 +16 / +10
    Sync --> BP : 計滿 +96 / +2
    BP --> Active : 計滿 +48 / +33 (歸零循環)
```
## 3. 程式碼詳細解析 (Code Explanation)

本設計透過 **2 個時序 `process`**、**1 個組合 `process`** 與並行邏輯 assignment，精準產生 VESA 640×480 @ 60Hz 時序並繪製三色重疊幾何圖塊：

### 核心訊號流與實體介面方塊圖 (Signal Flow)

```mermaid
flowchart LR
    pin_in["實體輸入<br/>i_clk (100MHz / Pin Y9)<br/>i_rst (Pin M15)"] --> div["1. 時脈分頻器<br/>divcnt (0..1) → divclk (25MHz)"]
    div -->|divclk| cnt["2. 雙層掃描計數器<br/>h_cnt (0..799) / v_cnt (0..524)"]
    cnt -->|h_cnt, v_cnt| sync["3. 同步訊號產生<br/>H (Pin V4) / V (Pin U6)"]
    cnt -->|h_cnt, v_cnt| von["4. 有效區判定<br/>video_on / (horizontal, vertical)"]
    von -->|video_on, 座標| disp["5. 畫面渲染引擎<br/>picture_display"]
    disp --> out["RGB 類比輸出<br/>red[3:0] / green[3:0] / blue[3:0]"]
```

### 各模組功能與程式碼對應表

| 模組 / 區塊 | 觸發條件 (敏感列表) | 重置行為 (`i_rst = '1'`) | 核心運作邏輯 | 對應規格 / 設計目的 |
| :--- | :--- | :--- | :--- | :--- |
| **時序常數定義**<br/>`H_*` / `V_*` | 編譯期常數 | — | • 水平：`640 + 16 + 96 + 48 = 800`<br/>• 垂直：`480 + 10 + 2 + 33 = 525` | 定義標準 VESA 640×480 @ 60Hz 掃描邊界參數 |
| **1. 時脈分頻器**<br/>`divcnt` / `divclk` | `i_clk`, `i_rst` | `divcnt <= 0`<br/>`divclk <= '0'` | `divcnt` 在 `0` 與 `1` 間切換，每達 `1` 翻轉一次 `divclk` | 將板載 100MHz 除 4 得到 **25MHz Pixel Clock**（實際標準約 25.175MHz） |
| **2. 雙層掃描計數器**<br/>`h_cnt` / `v_cnt` | `divclk`, `i_rst` | `h_cnt <= 0`<br/>`v_cnt <= 0` | `h_cnt` 從 `0` 計至 `799` 後歸零並讓 `v_cnt + 1`；`v_cnt` 從 `0` 計至 `524` 後歸零 | 建立二維掃描座標，同步驅動水平換行與垂直換幀 |
| **3. 同步訊號產生**<br/>`H` / `V` | 組合邏輯 (並行) | — | • `H = '0'` 當 `656 ≤ h_cnt < 752`（96 拍）<br/>• `V = '0'` 當 `490 ≤ v_cnt < 492`（2 行） | 產生**負極性**的 HSYNC 與 VSYNC 脈衝，通知螢幕換行與換頁 |
| **4. 有效區判定**<br/>`video_on` | 組合邏輯 (並行) | — | 當 `h_cnt < 640` 且 `v_cnt < 480` 時為 `true`，並將計數值映射至 `horizontal` / `vertical` | 區分「有效顯示區」與「消隱區（Blanking）」 |
| **5. 畫面渲染引擎**<br/>`picture_display` | `horizontal`, `vertical`, `video_on` | — | 依即時座標獨立控制 `red`、`green`、`blue` 為 `"1111"` 或 `"0000"`；若 `video_on = false` 則強制全輸出 `"0000"` | 繪製三色重疊矩形，並提供**消隱保護**避免干擾同步訊號 |

### 三色圖塊座標與疊加混色對照表

| 圖塊 / 混色區域 | X 軸範圍 (`horizontal`) | Y 軸範圍 (`vertical`) | RGB 輸出 (`R, G, B`) | 螢幕顯示顏色 |
| :--- | :---: | :---: | :---: | :---: |
| **紅色矩形 (R)** | `1 ~ 349` | `0 ~ 359` | `1111, 0000, 0000` | 🔴 紅色（左上） |
| **綠色矩形 (G)** | `251 ~ 639` | `0 ~ 359` | `0000, 1111, 0000` | 🟢 綠色（右側） |
| **藍色矩形 (B)** | `151 ~ 499` | `121 ~ 479` | `0000, 0000, 1111` | 🔵 藍色（下方） |
| **R + G 重疊區** | `251 ~ 349` | `0 ~ 120` | `1111, 1111, 0000` | 🟡 黃色 |
| **R + B 重疊區** | `151 ~ 250` | `121 ~ 359` | `1111, 0000, 1111` | 🟣 洋紅色 |
| **G + B 重疊區** | `350 ~ 499` | `121 ~ 359` | `0000, 1111, 1111` | 🩵 青色 |
| **R + G + B 重疊區** | `251 ~ 349` | `121 ~ 359` | `1111, 1111, 1111` | ⚪ 白色（中央） |

> **關鍵設計亮點**：
> 1. **Blanking 消隱保護機制**：在 `video_on = false`（前肩、同步脈衝、後肩）期間強制將 `red`、`green`、`blue` 拉低為 `"0000"`，確保類比 VGA 顯示器不會在回掃期間產生殘影或色彩準位異常。
> 2. **獨立通道混色邏輯**：紅、綠、藍三個 `if` 判斷式彼此獨立運作而非 `elsif`，因此在座標重疊處能自然將對應通道同時拉高為 `"1111"`，精準疊加出黃、洋紅、青、白四種次要色。

### 實機顯示驗證 (Hardware Display Verification)
<img width="4096" height="3072" alt="IMG20261216172047" src="https://github.com/user-attachments/assets/650ec084-89c7-4a10-bc69-f47d721453e3" />

* **標準 VGA 時序穩定輸出 (640×480 @ 60Hz)**：螢幕能正常鎖定並滿版呈現清晰穩定的畫面，無破圖、閃爍或偏移現象，驗證 100MHz 除頻至 25MHz 像素時脈，以及 `H`（HSYNC）、`V`（VSYNC）同步訊號均符合 VESA 標準。
* **多圖層幾何圖塊渲染**：有效顯示區內精準繪製出三個不同位置與尺寸的矩形色塊，並透過紅、綠、藍三通道 4-bit 獨立控制產生正確的疊加混色效果：
  * **基礎三原色**：左上為紅色（R）、右側為綠色（G）、下方為藍色（B）。
  * **重疊混色驗證**：紅＋綠重疊區顯示**黃色**、紅＋藍重疊區顯示**洋紅色（紫紅）**、綠＋藍重疊區顯示**青色**，而三色共同重疊的中央區域正確混出**白色**。
* **背景與消隱區控制**：非圖塊區域與消隱區（Blanking）皆穩定輸出純黑色（RGB = `0000`），驗證 `h_cnt`、`v_cnt` 座標掃描與 `video_on` 消隱保護邏輯運作正常。
  ## 3. 程式碼詳細解析 (Code Explanation)

本設計透過 **2 個時序 `process`**、**1 個組合 `process`** 與並行邏輯 assignment，精準產生 VESA 640×480 @ 60Hz 時序並繪製三色重疊幾何圖塊：

### 核心訊號流與實體介面方塊圖 (Signal Flow)

```mermaid
flowchart LR
    pin_in["實體輸入<br/>i_clk (100MHz / Pin Y9)<br/>i_rst (Pin M15)"] --> div["1. 時脈分頻器<br/>divcnt (0..1) → divclk (25MHz)"]
    div -->|divclk| cnt["2. 雙層掃描計數器<br/>h_cnt (0..799) / v_cnt (0..524)"]
    cnt -->|h_cnt, v_cnt| sync["3. 同步訊號產生<br/>H (Pin V4) / V (Pin U6)"]
    cnt -->|h_cnt, v_cnt| von["4. 有效區判定<br/>video_on / (horizontal, vertical)"]
    von -->|video_on, 座標| disp["5. 畫面渲染引擎<br/>picture_display"]
    disp --> out["RGB 類比輸出<br/>red[3:0] / green[3:0] / blue[3:0]"]
```



