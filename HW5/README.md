# HW5：LED 雙人乒乓球對戰系統 (FPGA Ping-Pong Game on EGO-XZ7)

## 1. 需求規格 (Specification)

### 基本題功能
* **雙人按鍵發球與擊球控制 (`btn_l` / `btn_r`)**：支援左（`BTNL`）、右（`BTNR`）兩名玩家透過實體按鈕進行發球與回擊，並具備中央重置鍵（`BTNC` / `rst`）隨時將賽局歸零。
* **8 顆 LED 球體軌跡移動 (`led_out[7:0]`)**：透過除頻器產生慢速遊戲時脈，驅動光點在 EGO-XZ7 開發板的 8 顆實體 LED（`LD7` 至 `LD0`）之間左右來回移動，模擬乒乓球飛行軌跡。
* **三階段遊戲狀態機 (`WAIT_SERVE` $\rightarrow$ `PLAYING` $\rightarrow$ `SHOW_SCORE`)**：具備完整的「等待發球」、「對戰進行中」與「得分顯示」狀態循環，得分時將 8 顆 LED 切換為二進制計分板（高 4 位元顯示左方分數 `score_l`、低 4 位元顯示右方分數 `score_r`）。

### 加分題 / 進階設計與遊戲機制選擇
* **10-bit 擴展球道與出界緩衝設計 (`ball_reg[9:0]`)**：內部採用 10-bit 位移暫存器模擬球體位置，僅將中間 8 個有效位元 `ball_reg(8 downto 1)` 映射至實體 LED，兩端額外保留 `ball_reg(9)`（左出界區）與 `ball_reg(0)`（右出界區）作為擊球容錯與出界判定緩衝。
* **提早揮拍犯規判定 (Early Swing Penalty)**：防止玩家在球尚未進入擊球區時瘋狂連按按鈕作弊；當球還在對方半場或中場（如往右飛時 `ball_reg(1)` 與 `ball_reg(0)` 皆為 `'0'`）卻提早按下 `btn_r`，系統立即判定失誤並讓對手直接得分。
* **4-bit LFSR 偽隨機動態球速 (`lfsr_reg` & `speed_limit`)**：內建線性回饋移位暫存器（多項式 $x^4 + x^3 + 1$，初始種子 `"1011"`），每次成功擊球或重新發球時動態擷取亂數調整除頻週期（`DIV_CNT + speed_limit`），讓每回合球速產生隨機變化。
* **動態發球權輪替機制**：在 `SHOW_SCORE` 結束準備進入下一局時，系統自動比較雙方比分（`score_l > score_r`），將發球權交給領先方（或依比數決定發球側 `ball_reg` 初始位置）。

---

## 2. 系統分析與架構拆解 (Breakdown)

依照 Top-Down 設計方法，將頂層模組 `pingpong_top` 從「開發板實體 I/O」一路拆解至「核心運算子模組」：

```text
                [ FPGA LED 雙人乒乓球對戰系統 (Top: pingpong_top) ]
               /               |                 |                \
     [時脈與亂數模組]     [核心狀態機]      [球道與方向控制]     [計分與顯示多工]
        /        \            |             /         \          /          \
  [除頻/邊緣]  [4-bit LFSR] [3-State FSM] [10b球道]  [移動方向] [雙邊計分器] [LED多工輸出]

I/O 埠、硬體方塊圖與 EGO-XZ7 實體腳位配置 (Block Diagram & XDC Pinout)
                    +-------------------------------------------+
   clk (Pin Y9)  -->|                                           |--> led_out[7] (Pin U14)
   rst (Pin P16) -->|           entity: pingpong_top            |--> led_out[6] (Pin U19)
 btn_l (Pin N15) -->|   (XC7Z020-CLG484-1 / EGO-XZ7 Board)      |--> led_out[5..2] (W22..U22)
 btn_r (Pin R18) -->|  [LFSR+Div] -> [3-State FSM] -> [LED MUX] |--> led_out[1] (Pin T21)
                    |                                           |--> led_out[0] (Pin T22)
                    +-------------------------------------------+

有限狀態機 (FSM)
                  [ rst = '1' (按下 BTNC) ]
                             |
                             v
               +---------------------------+
               |        WAIT_SERVE         | <-- led_out 顯示發球位置
               |    (等待發球方按下按鍵)     |     左發: ball_reg(8)='1'
               +---------------------------+     右發: ball_reg(1)='1'
                             |
          (ball_reg(8)='1' 且 btn_l='1') 或
          (ball_reg(1)='1' 且 btn_r='1')
                             v
               +---------------------------+
               |          PLAYING          | <-- led_out 顯示球體移動
               |   (球體移動與擊球判定中)    |     擊球成功 -> dir 反向並繼續
               +---------------------------+
                             |
             漏接出界 (ball_reg(0) 或 (9)='1')
             或 提早揮拍犯規 (Early Swing)
                             v
               +---------------------------+
               |        SHOW_SCORE         | <-- led_out = score_l & score_r
               |    (計分板顯示維持約 2 秒)  |     delay_cnt 從 0 計數至 10
               +---------------------------+
                             |
                      delay_cnt >= 10
               (依比分決定下一局發球權位置)
                             +-----> 回到 WAIT_SERVE

