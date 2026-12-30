# HW1：兩計數器交流 (two counter by switching count)

## 1. 需求規格
### 基本題功能
* **雙模式交替計數**：設計一個具備上下限邊界控制的雙計數器系統，能自動在「上數計數器（`cnt1`）」與「下數計數器（`cnt2`）」之間交替切換運作。
* **非同步重置 (Asynchronous Reset)**：當 `i_rst = '1'` 時，系統立即歸零重置，`cnt1` 載入下限值 `i_downLim`，`cnt2` 載入上限值 `i_upLim`，狀態機回到初始狀態 `'0'`。
* **拼接輸出顯示**：透過 8-bit 輸出埠 `o_cnt`，將下數計數器置於高 4 位元（`cnt2`）、上數計數器置於低 4 位元（`cnt1`）同步輸出。
* 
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
## 3. 程式碼詳細解析 (Code Explanation)

本設計採用 **5 個並行 `process`** 搭配 **Mermaid 訊號流與表格**，將功能拆解如下：

### 核心訊號流方塊圖 (Signal Flow)

```mermaid
flowchart LR
    div["div_clk<br/>除頻器 (div_cnt(1))"] -->|cnt_clk| cnt["cnt_process<br/>cnt1 上數 / cnt2 下數"]
    div -->|cnt_clk| ns["ns_process<br/>邊界觸發 nextState"]
    ns -->|nextState| prens["prens_process<br/>延遲一拍記錄"]
    ns -->|nextState| fsm["fsm<br/>上升緣偵測切換 state"]
    prens -->|preNextState| fsm
    fsm -->|state| cnt
    cnt -->|cnt2 & cnt1| out["o_cnt[7:0]<br/>高低 4-bit 拼接輸出"]
```

### 各模組功能與程式碼對應表

| 模組 (`process`) | 觸發條件 (敏感列表) | 重置行為 (`i_rst = '1'`) | 核心運作邏輯 | 對應規格 / 設計目的 |
| :--- | :--- | :--- | :--- | :--- |
| **`div_clk`**<br/>除頻器 | `i_clk`, `i_rst` | `div_cnt` 歸零 | 每遇 `i_clk` 上升緣即加 1，並取 `div_cnt(1)` 作為 `cnt_clk` | 產生較慢的計數時脈（`i_clk` 的 1/4 頻率），方便觀察模擬波形 |
| **`cnt_process`**<br/>雙向計數器 | `cnt_clk`, `i_rst` | `cnt1 <= i_downLim`<br/>`cnt2 <= i_upLim` | • `state = '0'`：`cnt1` 累加，達 `i_upLim` 歸回 `i_downLim`<br/>• `state = '1'`：`cnt2` 遞減，達 `i_downLim` 歸回 `i_upLim` | 實現具備上下限邊界控制的雙模式交替計數 |
| **`ns_process`**<br/>換態觸發 | `cnt_clk`, `i_rst` | `nextState <= '0'` | • `nextState = '0'`：若 `cnt1 >= i_upLim` 或 `cnt2 <= i_downLim` 則翻轉為 `'1'`<br/>• `nextState = '1'`：下一拍自動翻轉回 `'0'` | 偵測計數到達邊界，產生單一 `cnt_clk` 週期寬度的切換脈波 |
| **`prens_process`**<br/>邊緣暫存 | `i_clk`, `i_rst` | `preNextState <= '0'` | 每遇 `i_clk` 上升緣，將目前的 `nextState` 存入 `preNextState` | 用高速時脈 `i_clk` 延遲一拍，協助抓出 `nextState` 的上升緣 |
| **`fsm`**<br/>狀態機切換 | `i_clk`, `i_rst` | `state <= '0'` | 僅在 `preNextState = '0' and nextState = '1'` 時執行 `state <= not state` | **上升緣偵測**：避免 `nextState = '1'` 跨越多個 `i_clk` 週期時重複切換狀態 |
| **並行賦值**<br/>輸出拼接 | 持續連線 | — | `o_cnt <= cnt2 & cnt1;` | 將下數 `cnt2` 置於高 4 位元 `[7:4]`、上數 `cnt1` 置於低 4 位元 `[3:0]` |

### 狀態切換與波形驗證對應 (`i_upLim = 6`, `i_downLim = 3`)

```mermaid
stateDiagram-v2
    [*] --> S0 : i_rst = '1'<br/>(cnt2=6, cnt1=3 → o_cnt=0x63)

    state "state = '0' (上數階段)<br/>cnt2 固定為 6，cnt1 從 3→6<br/>o_cnt: 63 → 64 → 65 → 66" as S0
    state "state = '1' (下數階段)<br/>cnt1 固定為 3，cnt2 從 6→3<br/>o_cnt: 63 → 53 → 43 → 33" as S1

    S0 --> S1 : cnt1 >= i_upLim (6)<br/>nextState 上升緣觸發<br/>cnt1 歸回 3 (0x63)
    S1 --> S0 : cnt2 <= i_downLim (3)<br/>nextState 上升緣觸發<br/>cnt2 歸回 6 (0x63)
```

> **關鍵設計亮點**：因為 `ns_process` 跑在慢速的 `cnt_clk`，而 `fsm` 跑在快速的 `i_clk`，直接判斷 `nextState = '1'` 會導致狀態在同一次達標期間來回亂跳。透過 `prens_process` 搭配 `preNextState = '0' and nextState = '1'` 的**邊緣偵測機制**，確保每次到達邊界時 `state` 只會精準翻轉一次。

### 模擬波形驗證 (Simulation Waveform Verification)
<img width="1600" height="559" alt="hw11" src="https://github.com/user-attachments/assets/9f4abe0e-957e-4e36-8efb-8538a1638807" />
<img width="1596" height="840" alt="hw12" src="https://github.com/user-attachments/assets/4276406f-1d55-4127-bd8b-e9cc32a5bd94" />
<img width="1610" height="840" alt="hw13" src="https://github.com/user-attachments/assets/d46f0555-5859-4ffa-9a6d-58a773445212" />

* **邊界設定正確**：設定上限 `i_upLim[3:0] = 6`、下限 `i_downLim[3:0] = 3`，所有計數變化皆嚴格限制在 `3` 到 `6` 的範圍內。
* **雙模式交替計數與拼接輸出 (`o_cnt[7:0]`)**：輸出以兩位十六進位呈現（高 4 位元為下數 `cnt2`，低 4 位元為上數 `cnt1`）。波形依序循環為：
  * **上數階段**：`63` → `64` → `65` → `66`（`cnt2` 固定為 `6`，`cnt1` 從 `3` 上數至 `6`）
  * **下數階段**：`63` → `53` → `43` → `33`（`cnt1` 固定為 `3`，`cnt2` 從 `6` 下數至 `3`）
* **初始狀態符合預期**：每個交替循環的起點皆回到 `63`（高 4 位元 `cnt2 = 6` 為上限，低 4 位元 `cnt1 = 3` 為下限），與規格要求的重置載入值完全一致。


