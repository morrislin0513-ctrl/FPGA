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

