# HW5：LED 雙人乒乓球對戰系統 (Making a pingpong game by VGA)
[點這裡觀看 HW5 實作影片](https://youtu.be/C6gMq6zyqo4)
根據實機操作影片，系統運作完全符合需求規格：
* **雙人按鍵發球與擊球控制 (`btn_l` / `btn_r` / `rst`)**：左右兩名玩家皆可透過實體按鈕（`BTNL`、`BTNR`）進行發球與回擊，按下中央重置鍵（`BTNC`）也能隨時將賽局與比分歸零。
* **8 顆 LED 球體軌跡移動 (`led_out[7:0]`)**：除頻後的遊戲時脈穩定驅動光點在開發板的 8 顆 LED（`LD7` 至 `LD0`）之間左右來回移動，清晰模擬乒乓球來回飛行軌跡。
* **三階段遊戲狀態機 (`WAIT_SERVE` → `PLAYING` → `SHOW_SCORE`)**：完整展現「等待發球」、「對戰進行中」與「得分顯示」的狀態循環；任一方得分時，8 顆 LED 立即切換為二進制計分板（高 4 位元顯示左方分數 `score_l`、低 4 位元顯示右方分數 `score_r`），驗證功能正常。
* 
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


    
