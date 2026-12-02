# HW1：雙向交替上下數計數器 (Alternating Up/Down Counter)

## 1. 需求規格 (Specification)

### 基本題功能
* **雙模式交替計數**：設計一個具備上下限邊界控制的雙計數器系統，能自動在「上數計數器（`cnt1`）」與「下數計數器（`cnt2`）」之間交替切換運作。
* **非同步重置 (Asynchronous Reset)**：當 `i_rst = '1'` 時，系統立即歸零重置，`cnt1` 載入下限值 `i_downLim`，`cnt2` 載入上限值 `i_upLim`，狀態機回到初始狀態 `'0'`。
* **拼接輸出顯示**：透過 8-bit 輸出埠 `o_cnt`，將下數計數器置於高 4 位元（`cnt2`）、上數計數器置於低 4 位元（`cnt1`）同步輸出。
* 
## 2. 系統分析與架構拆解 (Functional Breakdown)

依照 Top-Down 設計方法，將頂層模組 `code` 拆解為四個核心功能子模組：
                  [ 雙向交替計數器系統 (Top: code) ]
             /               |               |              \
     [除頻器模組]      [狀態控制模組]    [雙向計數模組]     [輸出整合模組]
        |               /         \        /       \             |
  [產生 cnt_clk]  [邊緣偵測]   [FSM狀態] [cnt1上數] [cnt2下數]  [高低位元拼接]

I/O 埠與硬體方塊圖 (Block Diagram)
                    +-----------------------------------+
   i_clk (1-bit) -->|                                   |
   i_rst (1-bit) -->|           entity: code            |--> o_cnt[7:0] (8-bit)
 i_upLim[3:0]    -->|  (div_clk + FSM + cnt1/cnt2)      |    ├─ [7:4]: cnt2 (下數)
 i_downLim[3:0]  -->|                                   |    └─ [3:0]: cnt1 (上數)
                    +-----------------------------------+
                    
有限狀態機 (FSM State Diagram)
           [ i_rst = '1' ]
                  |
                  v
        +-------------------+
        |    State = '0'    |  <-- cnt1 執行上數 (i_downLim -> i_upLim)
        |  (cnt1 運作中)     |      cnt2 維持不變
        +-------------------+
           |             ^
  cnt1 >= i_upLim        |  cnt2 <= i_downLim
 (產生 nextState 上升緣)  | (產生 nextState 上升緣)
           v             |
        +-------------------+
        |    State = '1'    |  <-- cnt2 執行下數 (i_upLim -> i_downLim)
        |  (cnt2 運作中)     |      cnt1 維持不變
        +-------------------+


