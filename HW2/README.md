# HW2：PWM 呼吸燈模擬(Breathing LED Simulation)

## 1. 需求規格

### 基本題功能
* **雙狀態 PWM 調變 (`LED_ON` / `LED_OFF`)**：透過有限狀態機（FSM）交替切換高低準位輸出（`pwm_out`），在固定 PWM 週期（`PWM_PERIOD`）內精準分配亮起時間（`on_time`）與熄滅時間（`off_time`）。
* **漸變呼吸燈效果**：亮度階數（`duty_level`）能從最暗（`0`）線性遞增至最亮（`DUTY_STEPS = 100`），到達頂點後自動反轉方向（`direction`），再線性遞減回最暗，形成平滑的呼吸循環。
* **視覺暫留維持控制 (`HOLD_CYCLES`)**：每個亮度階級均維持 `HOLD_CYCLES = 4` 個完整 PWM 週期後才更新至下一階，確保人眼可清晰觀察到平滑的明暗漸變過程。
  
## 2. 系統分析與架構拆解 (Breakdown)

依照 Top-Down 設計方法，將頂層模組 `pwm_fsm` 拆解為四個核心功能子模組：

```mermaid
flowchart TD
    Top["PWM 呼吸燈控制器系統 (Top: pwm_fsm)"]

    Top --> Time["時間參數運算"]
    Top --> FSM["核心狀態機"]
    Top --> Cnt["多層級計數器"]
    Top --> Ctrl["亮度方向控制"]

    Time --> T1["on_time"]
    Time --> T2["off_time"]
    FSM --> F1["LED_ON / LED_OFF"]
    Cnt --> C1["on"]
    Cnt --> C2["off"]
    Cnt --> C3["hold"]
    Ctrl --> D1["duty_level"]
    Ctrl --> D2["direction"]
```

### I/O 埠與硬體方塊圖 (Block Diagram)

```mermaid
flowchart LR
    subgraph Inputs ["輸入與參數 (Inputs & Generic)"]
        direction TB
        clk["clk (1-bit)"]
        rst["rst (1-bit)"]
        gen["Generic:<br/>• CLK_FREQ = 100,000,000<br/>• DUTY_STEPS = 100<br/>• HOLD_CYCLES = 4"]
    end

    subgraph Core ["entity: pwm_fsm"]
        direction TB
        logic["pwm_fsm 核心邏輯"]
    end

    subgraph Outputs ["輸出訊號 (Outputs)"]
        direction TB
        pwm["pwm_out (1-bit)"]
        on_c["on_counter_out (natural)"]
        off_c["off_counter_out (natural)"]
        hold_c["hold_counter_out (0..3)"]
        duty["duty_level_out (0..100)"]
    end

    clk --> Core
    rst --> Core
    gen -.-> Core
    Core --> pwm
    Core --> on_c
    Core --> off_c
    Core --> hold_c
    Core --> duty
```

### 有限狀態機 (FSM)

```mermaid
stateDiagram-v2
    [*] --> LED_OFF : rst = '1'
    
    state "LED_OFF<br/>pwm_out = '0'<br/>(off_counter 計數)<br/>duty_level = 0 時停留於此" as LED_OFF
    state "LED_ON<br/>pwm_out = '1'<br/>(on_counter 計數)<br/>duty_level = 100 時停留於此" as LED_ON

    LED_OFF --> LED_ON : on_counter 計滿 (且 off_time > 0)
    LED_ON --> LED_OFF : off_time = 0 或 on_time = 0 或 off_counter 計滿
```
## 3. 程式碼詳細解析 (Code Explanation)

本設計透過 `generic` 參數化設定與 **7 個主要 `process`**（含 1 個組合邏輯、6 個時序邏輯），精準控制 PWM 週期、亮度階數與視覺暫留維持時間：

### 核心訊號流方塊圖 (Signal Flow)

```mermaid
flowchart LR
    gen["Generic 參數<br/>CLK_FREQ / DUTY_STEPS / HOLD_CYCLES"] -.-> calc["時間參數運算<br/>on_time / off_time"]
    ctrl["亮度與方向控制<br/>duty_level / direction"] -->|next_duty_level| fsm["核心 FSM 狀態機<br/>LED_ON / LED_OFF"]
    calc -->|on_time / off_time| fsm
    calc -->|on_time / off_time| cnt["on / off 計數器"]
    fsm -->|state| cnt
    cnt -->|pwm_done| hold["hold_counter<br/>(維持 HOLD_CYCLES 次)"]
    hold -->|更新致能| ctrl
    fsm -->|state & on_time>0| out["pwm_out 輸出"]
```

### 各模組功能與程式碼對應表

| 模組 / 區塊 | 觸發條件 (敏感列表) | 重置行為 (`rst = '1'`) | 核心運作邏輯 | 對應規格 / 設計目的 |
| :--- | :--- | :--- | :--- | :--- |
| **參數與斷言**<br/>`PWM_PERIOD` / `assert` | 編譯期常數 | — | `PWM_PERIOD = CLK_FREQ / (30 * HOLD_CYCLES)`；檢查 `DUTY_STEPS >= 2` 且週期足夠切分 | 確保 PWM 頻率與視覺暫留更新率合理，避免除以零或解析度不足 |
| **時間參數運算**<br/>`on_time` / `off_time` | 組合邏輯 (並行) | — | `on_time = (P/N)*d + ((P mod N)*d)/N`<br/>`off_time = PWM_PERIOD - on_time` | 含餘數補償運算，精準將 `PWM_PERIOD` 分配給亮起與熄滅時間 |
| **下一階亮度運算**<br/>`next_duty_level` | `duty_level`, `direction` | — | • `direction = '1'`：遞增（達上限 `DUTY_STEPS` 改減 1）<br/>• `direction = '0'`：遞減（達下限 `0` 改加 1） | 預先計算下一階目標亮度，供狀態機與暫存器在週期結束時無縫切換 |
| **週期完成偵測**<br/>`pwm_done` | 組合邏輯 (並行) | — | 在 `LED_OFF` 計滿 `off_time - 1`，或 `duty=100%`（`off_time = 0`）且 `LED_ON` 計滿時拉高為 `'1'` | 標記單一完整 PWM 週期結束，作為維持計數器的觸發脈波 |
| **核心狀態機**<br/>`state` | `clk`, `rst` | `state <= LED_OFF` | 在 `LED_ON` 與 `LED_OFF` 之間切換，並特別處理 `on_time = 0`（全暗）與 `off_time = 0`（全亮）的邊界條件 | 實現雙狀態 PWM 調變，並防止全亮/全暗時發生卡死或異常毛刺 |
| **亮/暗計數器**<br/>`on_counter` / `off_counter` | `clk`, `rst` | 皆歸零 (`0`) | 僅在對應狀態且時間大於 0 時累加，計滿 `on_time - 1` / `off_time - 1` 後歸零 | 精準計數目前狀態的高/低準位持續時間 |
| **維持計數器**<br/>`hold_counter` | `clk`, `rst` | `hold_counter <= 0` | 每逢 `pwm_done = '1'` 累加 1，計滿 `HOLD_CYCLES - 1`（3）後歸零 | 確保每個亮度階級維持 4 個完整 PWM 週期（視覺暫留控制） |
| **亮度與方向更新**<br/>`duty_level` / `direction` | `clk`, `rst` | `duty_level <= 0`<br/>`direction <= '1'` | 僅在 `pwm_done = '1'` 且 `hold_counter = HOLD_CYCLES - 1` 時更新 `duty_level` 並於頂點/底點反轉 `direction` | 實現從 0 → 100 → 0 的平滑線性呼吸循環 |
| **輸出邏輯**<br/>`pwm_out` | 組合邏輯 (並行) | 強制 `'0'` | `rst = '0' and state = LED_ON and on_time > 0` 時輸出 `'1'`，其餘為 `'0'` | 輸出最終 PWM 脈波，並同步輸出各內部計數器供模擬觀測 |

### 呼吸燈狀態與亮度更新流程圖

```mermaid
stateDiagram-v2
    [*] --> LED_OFF : rst = '1'<br/>(duty=0, dir='1')

    state "LED_OFF<br/>pwm_out = '0'<br/>off_counter 計數" as LED_OFF
    state "LED_ON<br/>pwm_out = '1'<br/>on_counter 計數" as LED_ON

    LED_OFF --> LED_ON : off_counter 計滿<br/>且 on_time > 0
    LED_ON --> LED_OFF : on_counter 計滿<br/>且 off_time > 0
    LED_ON --> LED_ON : off_time = 0 (100% 亮度維持)
    LED_OFF --> LED_OFF : on_time = 0 (0% 亮度維持)
```

> **關鍵設計亮點**：
> 1. **餘數補償算法**：`on_time` 使用 `(PWM_PERIOD / DUTY_STEPS) * duty_level + ((PWM_PERIOD mod DUTY_STEPS) * duty_level) / DUTY_STEPS`，有效避免整數除法造成的截斷誤差，讓亮度曲線更線性。
> 2. **極端邊界保護**：針對 `duty_level = 0`（`on_time = 0`）與 `duty_level = DUTY_STEPS`（`off_time = 0`）加入專屬條件判斷，確保 0% 全暗與 100% 全亮時狀態機仍能正常產生 `pwm_done` 並推動呼吸循環。

### 模擬波形驗證說明
<img width="1561" height="872" alt="hw22" src="https://github.com/user-attachments/assets/9b55c898-5828-45c3-9bac-fcebc29f5d75" />
<img width="1585" height="817" alt="hw21" src="https://github.com/user-attachments/assets/f03909a8-73b6-4abb-820a-7094620b876f" />
* **雙狀態 PWM 調變（亮／暗時間分配）：** 由 `pwm` 訊號可見，在每個固定週期內高低準位交替切換，並隨 `upbnd1`（亮起比例）與 `upbnd2`（熄滅比例）的數值互補變化，精準改變工作週期（Duty Cycle）。
* **漸變呼吸燈效果與方向反轉：** 狀態機 `state` 依序在 **`DKing`（變暗）** 與 **`BRing`（變亮）** 之間循環切換：
  * `DKing` 期間：`upbnd1` 由 `7` 線性遞減至 `0`、`upbnd2` 由 `0` 遞增至 `7`，`pwm` 逐漸變暗至全滅。
  * `BRing` 期間：到達端點後自動反轉方向，`upbnd1` 由 `0` 遞增至 `7`、`upbnd2` 由 `7` 遞減至 `0`，`pwm` 逐漸變亮至全亮。
* **亮度階級維持控制（視覺暫留）：** 由最下方的 `tick` 脈衝訊號可見，每個亮度階級都會維持一段完整時間，直到 `tick` 觸發才更新至下一階（`upbnd1` / `upbnd2` 加減 1），確保呼吸漸變平滑連續。
* **重置與邊界條件驗證（圖 2 黃線處約 `25.16 us`）：** 黃線標記處顯示系統位於 `BRing` 結束、`upbnd1 = 7` / `upbnd2 = 0`（最亮端點），確認到達頂點時能正確觸發狀態切換，無異常跳變或卡死。


