# HW5：LED 雙人乒乓球對戰系統 (Making a pingpong game by VGA)
[點這裡觀看 HW5 實作影片](https://youtu.be/C6gMq6zyqo4)
根據實機操作影片，系統運作完全符合需求規格：
* **雙人按鍵發球與擊球控制 (`btn_l` / `btn_r` / `rst`)**：左右兩名玩家皆可透過實體按鈕（`BTNL`、`BTNR`）進行發球與回擊，按下中央重置鍵（`BTNC`）也能隨時將賽局與比分歸零。
* **8 顆 LED 球體軌跡移動 (`led_out[7:0]`)**：除頻後的遊戲時脈穩定驅動光點在開發板的 8 顆 LED（`LD7` 至 `LD0`）之間左右來回移動，清晰模擬乒乓球來回飛行軌跡。
* **三階段遊戲狀態機 (`WAIT_SERVE` → `PLAYING` → `SHOW_SCORE`)**：完整展現「等待發球」、「對戰進行中」與「得分顯示」的狀態循環；任一方得分時，8 顆 LED 立即切換為二進制計分板（高 4 位元顯示左方分數 `score_l`、低 4 位元顯示右方分數 `score_r`），驗證功能正常。
  
## 1. 需求規格 (Specification)

### 基本題功能
* **雙人按鍵發球與擊球控制 (`btn_l` / `btn_r`)**：支援左（`BTNL`）、右（`BTNR`）兩名玩家透過實體按鈕進行發球與回擊，並具備中央重置鍵（`BTNC` / `rst`）隨時將賽局歸零。
* **8 顆 LED 球體軌跡移動 (`led_out[7:0]`)**：透過除頻器產生慢速遊戲時脈，驅動光點在 EGO-XZ7 開發板的 8 顆實體 LED（`LD7` 至 `LD0`）之間左右來回移動，模擬乒乓球飛行軌跡。
* **三階段遊戲狀態機 (`WAIT_SERVE` $\rightarrow$ `PLAYING` $\rightarrow$ `SHOW_SCORE`)**：具備完整的「等待發球」、「對戰進行中」與「得分顯示」狀態循環，得分時將 8 顆 LED 切換為二進制計分板（高 4 位元顯示左方分數 `score_l`、低 4 位元顯示右方分數 `score_r`）。
---
## 2. 系統分析與架構拆解 (Breakdown)

依照 Top-Down 設計方法，將頂層模組 `pingpong_top` 從「開發板實體 I/O」一路拆解至「核心運算子模組」：

```mermaid
flowchart TD
    Top["FPGA LED 雙人乒乓球對戰系統 (Top: pingpong_top)"]

    Top --> Clk["時脈與亂數模組"]
    Top --> FSM["核心狀態機"]
    Top --> Lane["球道與方向控制"]
    Top --> Score["計分與顯示多工"]

    Clk --> C1["除頻/邊緣"]
    Clk --> C2["4-bit LFSR"]
    FSM --> F1["3-State FSM"]
    Lane --> L1["10b球道"]
    Lane --> L2["移動方向"]
    Score --> S1["雙邊計分器"]
    Score --> S2["LED多工輸出"]
```

### I/O 埠、硬體方塊圖與 EGO-XZ7 實體腳位配置 (Block Diagram & XDC Pinout)

```mermaid
flowchart LR
    subgraph Inputs ["輸入訊號 (Inputs)"]
        direction TB
        clk["clk (Pin Y9)"]
        rst["rst (Pin P16)"]
        btn_l["btn_l (Pin N15)"]
        btn_r["btn_r (Pin R18)"]
    end

    subgraph Core ["entity: pingpong_top"]
        direction TB
        logic["(XC7Z020-CLG484-1 / EGO-XZ7 Board)<br/>[LFSR+Div] -> [3-State FSM] -> [LED MUX]"]
    end

    subgraph Outputs ["輸出訊號 (Outputs)"]
        direction TB
        l7["led_out[7] (Pin U14)"]
        l6["led_out[6] (Pin U19)"]
        l52["led_out[5..2] (W22..U22)"]
        l1["led_out[1] (Pin T21)"]
        l0["led_out[0] (Pin T22)"]
    end

    clk --> Core
    rst --> Core
    btn_l --> Core
    btn_r --> Core
    Core --> l7
    Core --> l6
    Core --> l52
    Core --> l1
    Core --> l0
```

### 有限狀態機 (FSM)

```mermaid
stateDiagram-v2
    [*] --> WAIT_SERVE : rst = '1' (按下 BTNC)

    state "WAIT_SERVE<br/>(等待發球方按下按鍵)<br/>led_out 顯示發球位置<br/>左發: ball_reg(8)='1' | 右發: ball_reg(1)='1'" as WAIT_SERVE
    state "PLAYING<br/>(球體移動與擊球判定中)<br/>led_out 顯示球體移動<br/>擊球成功 -> dir 反向並繼續" as PLAYING
    state "SHOW_SCORE<br/>(計分板顯示維持約 2 秒)<br/>led_out = score_l & score_r<br/>delay_cnt 從 0 計數至 10" as SHOW_SCORE

    WAIT_SERVE --> PLAYING : (ball_reg(8)='1' 且 btn_l='1') 或<br/>(ball_reg(1)='1' 且 btn_r='1')
    PLAYING --> SHOW_SCORE : 漏接出界 (ball_reg(0) 或 (9)='1')<br/>或 提早揮拍犯規 (Early Swing)
    SHOW_SCORE --> WAIT_SERVE : delay_cnt >= 10<br/>(依比分決定下一局發球權位置)
```
## 3. 程式碼詳細解析 (Code Explanation)

本設計透過 **10 個時序 `process`** 與並行多工輸出，在 EGO-XZ7 開發板上實現具備隨機球速、提早揮拍犯規判定與二進制計分板的雙人乒乓球對戰系統：

### 核心訊號流與實體介面方塊圖 (Signal Flow)

```mermaid
flowchart LR
    lfsr["4-bit LFSR<br/>lfsr_reg (亂數種子 1011)"] -->|speed_limit| div["動態除頻器與邊緣偵測<br/>div_counter → slow_clk"]
    btn["實體輸入按鍵<br/>btn_l (N15) / btn_r (R18)<br/>rst (BTNC / P16)"] --> fsm["核心狀態機<br/>WAIT_SERVE / PLAYING / SHOW_SCORE"]
    div -->|上升緣致能| fsm
    div -->|上升緣致能| ball["球道與方向控制<br/>ball_reg[9:0] / dir"]
    fsm -->|current_state| ball
    fsm -->|current_state| score["雙邊計分器與計時<br/>score_l / score_r / delay_cnt"]
    ball -->|ball_reg[8:1]| mux["LED 顯示多工器"]
    score -->|score_l & score_r| mux
    mux --> out["實體輸出<br/>led_out[7:0] (LD7..LD0)"]
```
## 3. 程式碼詳細解析 (Code Explanation)

本設計透過 **10 個時序 `process`** 與並行多工輸出，在 EGO-XZ7 開發板上實現具備隨機球速、提早揮拍犯規判定與二進制計分板的雙人乒乓球對戰系統：

### 核心訊號流與實體介面方塊圖 (Signal Flow)

```mermaid
flowchart LR
    lfsr["4-bit LFSR<br/>lfsr_reg (亂數種子 1011)"] -->|speed_limit| div["動態除頻器與邊緣偵測<br/>div_counter → slow_clk"]
    btn["實體輸入按鍵<br/>btn_l (N15) / btn_r (R18)<br/>rst (BTNC / P16)"] --> fsm["核心狀態機<br/>WAIT_SERVE / PLAYING / SHOW_SCORE"]
    div -->|上升緣致能| fsm
    div -->|上升緣致能| ball["球道與方向控制<br/>ball_reg[9:0] / dir"]
    fsm -->|current_state| ball
    fsm -->|current_state| score["雙邊計分器與計時<br/>score_l / score_r / delay_cnt"]
    ball -->|"ball_reg[8:1]"| mux["LED 顯示多工器"]
    score -->|"score_l & score_r"| mux
    mux --> out["實體輸出<br/>led_out[7:0] (LD7..LD0)"]
```



### 各模組功能與程式碼對應表

| 模組 / 區塊 | 觸發條件 (敏感列表) | 重置行為 (`rst = '1'` / `BTNC`) | 核心運作邏輯 | 對應規格 / 設計目的 |
| :--- | :--- | :--- | :--- | :--- |
| **LFSR 亂數產生器**<br/>`lfsr_reg` | `clk`, `rst` | `lfsr_reg <= "1011"` | 每拍左移並於 LSB 填入 `lfsr_reg(3) xor lfsr_reg(2)` | 產生 0～15 的偽隨機數，供球速微調使用 |
| **動態除頻與邊緣偵測**<br/>`div_counter` / `slow_clk` | `clk`, `rst` | 皆歸零 (`0`) | 計滿 `DIV_CNT + speed_limit` 時拉高 `slow_clk` 並透過 `slow_clk_reg` 偵測上升緣 | 產生約 0.2 秒/拍的慢速遊戲時脈，確保全系統同步更新一次 |
| **速度鎖存器**<br/>`speed_limit` | `clk`, `rst` | `speed_limit <= 0` | 在雙方成功擊球或得分顯示結束時，將目前的 `lfsr_reg` 轉成整數存入 | 動態改變回擊後的球速，增加對戰變化性 |
| **核心狀態機**<br/>`current_state` | `clk`, `rst` | `WAIT_SERVE` | 依發球按鍵、回擊成功、漏接出界、提早揮拍犯規與 `delay_cnt >= 10` 切換三種狀態 | 完整控管「等待發球 → 對戰進行中 → 得分顯示」遊戲循環 |
| **移動方向控制**<br/>`dir` | `clk`, `rst` | `dir <= '0'`（向右） | 發球時決定方向；對戰中成功回擊時反向（`'0'` 變 `'1'` 或 `'1'` 變 `'0'`） | 控制 `ball_reg` 的左移（向左飛）與右移（向右飛） |
| **10-bit 球道移位器**<br/>`ball_reg[9:0]` | `clk`, `rst` | `"0100000000"`<br/>（左方發球位） | `PLAYING` 時依 `dir` 左/右移位；出界或犯規時設定下局發球位；`SHOW_SCORE` 結束時依比分決定發球方 | 透過 10-bit 擴充球道容納左右兩側的「出界偵測緩衝區」 |
| **雙邊計分器**<br/>`score_l` / `score_r` | `clk`, `rst` | 皆歸零 (`"0000"`) | 當對方漏接出界（`ball_reg(0)`/`(9) = '1'`）或提早揮拍犯規時，己方分數 `+ 1` | 獨立紀錄左右兩位玩家的 4-bit 二進制得分 |
| **計分顯示延遲**<br/>`delay_cnt` | `clk`, `rst` | `delay_cnt <= 0` | 僅在 `SHOW_SCORE` 狀態下每拍累加，計滿 `10`（約 2 秒）後歸零並回到發球狀態 | 讓玩家有足夠時間看清 LED 計分板比分 |
| **LED 顯示多工器**<br/>`led_out[7:0]` | 組合邏輯 (並行) | — | • `SHOW_SCORE`：輸出 `score_l & score_r`<br/>• 其餘狀態：輸出 `ball_reg(8 downto 1)` | 共用 8 顆實體 LED 切換顯示「球體位置」與「二進制比分」 |

### 10-bit 球道 (`ball_reg`) 與實體 LED 映射表

| 位元位置 | `ball_reg(9)` | `ball_reg(8)` | `ball_reg(7..2)` | `ball_reg(1)` | `ball_reg(0)` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **實體對應** | 無（虛擬邊界） | `led_out[7]` (`LD7`) | `led_out[6..1]` (`LD6..LD1`) | `led_out[0]` (`LD0`) | 無（虛擬邊界） |
| **功能定義** | **左方出界區**<br/>（右方得分） | **左方擊球 / 發球區**<br/>（`btn_l` / `BTNL`） | **球道飛行區**<br/>（此時揮拍判為犯規） | **右方擊球 / 發球區**<br/>（`btn_r` / `BTNR`） | **右方出界區**<br/>（左方得分） |

> **關鍵設計亮點**：
> 1. **10-bit 球道緩衝設計**：實體 LED 只有 8 顆，但程式宣告 10-bit 的 `ball_reg[9:0]`，將頭尾的 `bit(9)` 與 `bit(0)` 作為**虛擬出界區**，讓漏接與壓線擊球的邊界判斷更直覺清晰。
> 2. **提早揮拍犯規判定 (Early Swing)**：在 `PLAYING` 狀態下，若球還在飛行區（未進入自己側的 2 個緩衝位元）就提前按下按鈕，系統會立即判定犯規並直接讓對手得分進入 `SHOW_SCORE`。

    
