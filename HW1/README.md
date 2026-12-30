# HW1：兩計數器交流 (two counter by switching count)

## 1. 需求規格
### 基本題功能
* **雙模式交替計數**：設計一個具備上下限邊界控制的雙計數器系統，能自動在「上數計數器（`cnt1`）」與「下數計數器（`cnt2`）」之間交替切換運作。
* **非同步重置 (Asynchronous Reset)**：當 `i_rst = '1'` 時，系統立即歸零重置，`cnt1` 載入下限值 `i_downLim`，`cnt2` 載入上限值 `i_upLim`，狀態機回到初始狀態 `'0'`。
* **拼接輸出顯示**：透過 8-bit 輸出埠 `o_cnt`，將下數計數器置於高 4 位元（`cnt2`）、上數計數器置於低 4 位元（`cnt1`）同步輸出。
* 
## 2. 系統分析與架構拆解 (Functional Breakdown)
## 2. 系統分析與架構拆解 (Functional Breakdown)

依照 Top-Down 設計方法，將頂層模組 `code` 拆解為四個核心功能子模組：

```mermaid
flowchart TD
    Top["雙向交替計數器系統 (Top: code)"]
    
    Top --> Div["除頻器模組"]
    Top --> Ctrl["狀態控制模組"]
    Top --> Cnt["雙向計數模組"]
    Top --> Out["輸出整合模組"]
    
    Div --> Div1["產生 cnt_clk"]
    Ctrl --> Ctrl1["邊緣偵測"]
    Ctrl --> Ctrl2["FSM狀態"]
    Cnt --> Cnt1["cnt1 上數"]
    Cnt --> Cnt2["cnt2 下數"]
    Out --> Out1["高低位元拼接"]
```

### I/O 埠與硬體方塊圖 (Block Diagram)

```mermaid
flowchart LR
    subgraph Inputs ["輸入訊號 (Inputs)"]
        direction TB
        clk["i_clk (1-bit)"]
        rst["i_rst (1-bit)"]
        up["i_uplim[3:0]"]
        down["i_downlim[3:0]"]
    end

    subgraph Core ["entity: code"]
        direction TB
        logic["div_clk + FSM + cnt1/cnt2"]
    end

    subgraph Outputs ["輸出訊號 (Outputs)"]
        direction TB
        ocnt["o_cnt[7:0] (8-bit)<br/>• [7:4]: cnt2 (下數)<br/>• [3:0]: cnt1 (上數)"]
    end

    clk --> Core
    rst --> Core
    up --> Core
    down --> Core
    Core --> ocnt
```

依照 Top-Down 設計方法，將頂層模組 `code` 拆解為四個核心功能子模組：

```text
          [ 雙向交替計數器系統 (Top: code) ]
             /          |           |          \
     [除頻器模組]  [狀態控制模組]  [雙向計數模組]  [輸出整合模組]
        /            /      \         /      \          \
[產生 cnt_clk]  [邊緣偵測] [FSM狀態] [cnt1上數] [cnt2下數] [高低位元拼接]
```

I/O 埠與硬體方塊圖 (Block Diagram)

```text
               +-----------------------------------+
  i_clk (1-bit) -->|                                   |
  i_rst (1-bit) -->|          entity: code             |--> o_cnt[7:0] (8-bit)
i_uplim[3:0]   -->|  (div_clk + FSM + cnt1/cnt2)      |    |- [7:4]: cnt2 (下數)
i_downlim[3:0] -->|                                   |    |_ [3:0]: cnt1 (上數)
               +-----------------------------------+
```
<img width="1600" height="559" alt="hw11" src="https://github.com/user-attachments/assets/9f4abe0e-957e-4e36-8efb-8538a1638807" />
<img width="1596" height="840" alt="hw12" src="https://github.com/user-attachments/assets/4276406f-1d55-4127-bd8b-e9cc32a5bd94" />
<img width="1610" height="840" alt="hw13" src="https://github.com/user-attachments/assets/d46f0555-5859-4ffa-9a6d-58a773445212" />
### 模擬波形驗證 (Simulation Waveform Verification)
* **邊界設定正確**：設定上限 `i_upLim[3:0] = 6`、下限 `i_downLim[3:0] = 3`，所有計數變化皆嚴格限制在 `3` 到 `6` 的範圍內。
* **雙模式交替計數與拼接輸出 (`o_cnt[7:0]`)**：輸出以兩位十六進位呈現（高 4 位元為下數 `cnt2`，低 4 位元為上數 `cnt1`）。波形依序循環為：
  * **上數階段**：`63` → `64` → `65` → `66`（`cnt2` 固定為 `6`，`cnt1` 從 `3` 上數至 `6`）
  * **下數階段**：`63` → `53` → `43` → `33`（`cnt1` 固定為 `3`，`cnt2` 從 `6` 下數至 `3`）
* **初始狀態符合預期**：每個交替循環的起點皆回到 `63`（高 4 位元 `cnt2 = 6` 為上限，低 4 位元 `cnt1 = 3` 為下限），與規格要求的重置載入值完全一致。


