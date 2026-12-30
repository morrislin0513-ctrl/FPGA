# HW3：呼吸燈板子(Breathing LED Board Implementation)
[點這裡觀看 HW3 呼吸燈實作影片](https://youtube.com/shorts/WFfTpWQso_g)
根據實機操作影片，系統運作完全符合需求規格：
* **雙狀態 PWM 調變 (`LED_ON` / `LED_OFF`)**：狀態機穩定在固定週期（`PWM_PERIOD`）內精準切換高低準位輸出（`pwm_out`），透過分配亮起時間（`on_time`）與熄滅時間（`off_time`）有效控制實體 LED 亮度。
* **漸變呼吸燈效果 (`duty_level` / `direction`)**：實體 LED 亮度從最暗（`0`）平滑遞增至最亮（`DUTY_STEPS = 100`），到達頂點後自動反轉方向再線性遞減回最暗，呈現完整的呼吸循環。
* **視覺暫留維持控制 (`HOLD_CYCLES = 4`)**：每個亮度階級皆穩定維持 4 個完整 PWM 週期後才更新，肉眼在實體 LED 上可清楚觀察到連續、平滑且無閃爍的明暗漸變效果。

## 1. 需求規格

### 基本題功能
* **雙狀態 PWM 調變 (`LED_ON` / `LED_OFF`)**：透過有限狀態機（FSM）交替切換高低準位輸出（`pwm_out`），在固定 PWM 週期（`PWM_PERIOD`）內精準分配亮起時間（`on_time`）與熄滅時間（`off_time`）。
* **漸變呼吸燈效果**：亮度階數（`duty_level`）從最暗（`0`）線性遞增至最亮（`DUTY_STEPS = 100`），到達頂點後自動反轉方向（`direction`），再線性遞減回最暗，形成平滑的呼吸循環。
* **視覺暫留維持控制 (`HOLD_CYCLES`)**：每個亮度階級維持 `HOLD_CYCLES = 4` 個完整 PWM 週期後才更新至下一階，確保人眼在實體 LED 上能觀察到連續且無閃爍的明暗漸變。
## 2. 系統分析與架構拆解 (Breakdown)

依照 Top-Down 設計方法，將實體系統從「開發板實體層（Board Level）」一路拆解至「暫存器傳輸層（RTL Sub-modules）」：

```mermaid
flowchart TD
    Top["FPGA 實體呼吸燈系統 (Board + RTL Top: pwm_fsm)"]

    Top --> HW["實體硬體約束層"]
    Top --> Time["時間參數運算"]
    Top --> FSM["核心狀態機"]
    Top --> Cnt["多層級計數與控制"]

    HW --> H1["100MHz時脈"]
    HW --> H2["I/O腳位"]
    Time --> T1["on_time"]
    Time --> T2["off_time"]
    FSM --> F1["LED_ON/OFF"]
    Cnt --> C1["on/off"]
    Cnt --> C2["hold_cnt"]
    Cnt --> C3["duty/dir"]
```

### I/O 埠、硬體方塊圖與實體腳位配置

```mermaid
flowchart LR
    subgraph Inputs ["輸入與參數 (Inputs & Generic)"]
        direction TB
        clk["clk (Pin Y9)"]
        rst["rst (Pin P16)"]
        gen["Generic (實體版):<br/>• CLK_FREQ = 100,000,000<br/>• DUTY_STEPS = 100<br/>• HOLD_CYCLES = 4"]
    end

    subgraph Core ["entity: pwm_fsm"]
        direction TB
        logic["[Timing Calc] -> [FSM] -> [Counters]"]
    end

    subgraph Outputs ["輸出訊號 (Outputs)"]
        direction TB
        pwm["pwm_out (Pin T22)"]
        on_c["on_counter_out (內部觀測)"]
        off_c["off_counter_out (內部觀測)"]
        hold_c["hold_counter_out (內部觀測)"]
        duty["duty_level_out (內部觀測)"]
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
    [*] --> LED_OFF : rst = '1' (按下 P16)

    state "LED_OFF<br/>(off_counter 計數中)<br/>pwm_out = '0' (LED 熄滅)<br/>當 duty_level = 0 時停留於此" as LED_OFF
    state "LED_ON<br/>(on_counter 計數中)<br/>pwm_out = '1' (LED 點亮)<br/>當 duty_level = 100 時停留於此" as LED_ON

    LED_OFF --> LED_ON : off_time = 0 或 off_counter 計滿 (且 on_time > 0)
    LED_ON --> LED_OFF : on_time = 0 或 on_counter 計滿 (且 off_time > 0)
```
## 3. 程式碼詳細解析 (Code Explanation)

本實體版設計透過 `generic` 參數化配置開發板 100MHz 時脈（`Pin Y9`），並由 **7 個核心 `process`**（含 1 個組合邏輯、6 個時序邏輯）搭配實體腳位約束，直接驅動板載 LED（`Pin T22`）產生平滑的呼吸燈效果：

### 核心訊號流與實體介面方塊圖 (Signal Flow)

```mermaid
flowchart LR
    gen["Generic 實體參數<br/>CLK_FREQ = 100MHz<br/>DUTY_STEPS = 100<br/>HOLD_CYCLES = 4"] -.-> calc["時間參數運算<br/>on_time / off_time"]
    pin_in["實體輸入腳位<br/>clk (Pin Y9)<br/>rst (Pin P16)"] --> fsm["核心 FSM 狀態機<br/>LED_ON / LED_OFF"]
    ctrl["亮度與方向控制<br/>duty_level / direction"] -->|next_duty_level| fsm
    calc -->|on_time / off_time| fsm
    calc -->|on_time / off_time| cnt["on / off 計數器"]
    fsm -->|state| cnt
    cnt -->|pwm_done| hold["hold_counter<br/>(維持 HOLD_CYCLES 次)"]
    hold -->|更新致能| ctrl
    fsm -->|state & on_time>0| out["實體輸出腳位<br/>pwm_out (Pin T22)"]
```

### 各模組功能與程式碼對應表

| 模組 / 區塊 | 觸發條件 (敏感列表) | 重置行為 (`rst = '1'` / `Pin P16`) | 核心運作邏輯 | 對應規格 / 實體設計目的 |
| :--- | :--- | :--- | :--- | :--- |
| **參數與斷言**<br/>`PWM_PERIOD` / `assert` | 編譯期常數 | — | `PWM_PERIOD = 100,000,000 / (30 * 4) = 833,333`；檢查 `DUTY_STEPS >= 2` 且週期足夠切分 | 搭配開發板 100MHz 時脈，將單一亮度階級控制在人眼視覺暫留的舒適更新頻率 |
| **時間參數運算**<br/>`on_time` / `off_time` | 組合邏輯 (並行) | — | `on_time = (P/N)*d + ((P mod N)*d)/N`<br/>`off_time = PWM_PERIOD - on_time` | 含餘數補償運算，消除整數除法誤差，讓實體 LED 亮度漸變更線性 |
| **下一階亮度運算**<br/>`next_duty_level` | `duty_level`, `direction` | — | • `direction = '1'`：遞增（達上限 `100` 改減 1）<br/>• `direction = '0'`：遞減（達下限 `0` 改加 1） | 預先計算下一階目標亮度，確保切換瞬間無縫銜接 |
| **週期完成偵測**<br/>`pwm_done` | 組合邏輯 (並行) | — | 在 `LED_OFF` 計滿 `off_time - 1`，或 `duty=100%`（`off_time = 0`）且 `LED_ON` 計滿時拉高為 `'1'` | 標記單一完整 PWM 週期結束，驅動維持計數器 |
| **核心狀態機**<br/>`state` | `clk`, `rst` | `state <= LED_OFF` | 在 `LED_ON` 與 `LED_OFF` 間切換，並處理 `on_time = 0`（全暗）與 `off_time = 0`（全亮）的邊界條件 | 實現雙狀態 PWM 調變，防止實體 LED 在極值狀態卡死或閃爍 |
| **亮/暗計數器**<br/>`on_counter` / `off_counter` | `clk`, `rst` | 皆歸零 (`0`) | 僅在對應狀態且時間大於 0 時累加，計滿 `on_time - 1` / `off_time - 1` 後歸零 | 精準分配實體 LED 的點亮與熄滅時間 |
| **維持計數器**<br/>`hold_counter` | `clk`, `rst` | `hold_counter <= 0` | 每逢 `pwm_done = '1'` 累加 1，計滿 `HOLD_CYCLES - 1`（3）後歸零 | 確保每個亮度階級維持 4 個完整 PWM 週期，達成連續無閃爍的視覺暫留 |
| **亮度與方向更新**<br/>`duty_level` / `direction` | `clk`, `rst` | `duty_level <= 0`<br/>`direction <= '1'` | 僅在 `pwm_done = '1'` 且 `hold_counter = 3` 時更新 `duty_level` 並於端點反轉 `direction` | 實現 `0 → 100 → 0` 的平滑呼吸燈循環 |
| **實體與觀測輸出**<br/>`pwm_out` / `*_out` | 組合邏輯 (並行) | `pwm_out` 強制 `'0'` | `rst = '0' and state = LED_ON and on_time > 0` 時輸出 `'1'` 至 `Pin T22`；其餘計數埠供模擬觀測 | 驅動實體 LED 亮滅（按下 `Pin P16` 重置鍵立即熄滅） |

### 實體狀態切換與邊界保護流程圖

```mermaid
stateDiagram-v2
    [*] --> LED_OFF : rst = '1' (按下 Pin P16)<br/>duty=0, dir='1'

    state "LED_OFF<br/>pwm_out = '0' (Pin T22 熄滅)<br/>off_counter 計數中" as LED_OFF
    state "LED_ON<br/>pwm_out = '1' (Pin T22 點亮)<br/>on_counter 計數中" as LED_ON

    LED_OFF --> LED_ON : off_counter 計滿<br/>且 on_time > 0
    LED_ON --> LED_OFF : on_counter 計滿<br/>且 off_time > 0
    LED_ON --> LED_ON : off_time = 0 (100% 全亮維持)
    LED_OFF --> LED_OFF : on_time = 0 (0% 全暗維持)
```

> **關鍵實體設計亮點**：
> 1. **100MHz 除頻與視覺暫留匹配**：透過 `PWM_PERIOD = CLK_FREQ / (30 * HOLD_CYCLES)`，將每個階級維持 4 個週期，避免實體 LED 因切換過快導致人眼無法察覺漸變，或過慢產生閃爍。
> 2. **零誤差餘數補償**：`on_time` 的餘數補償算式能確保在 `PWM_PERIOD = 833,333` 下，每一階（0～100）的亮度增減均勻平滑。

