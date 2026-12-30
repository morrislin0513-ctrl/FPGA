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
### 模擬波形驗證說明
<img width="1561" height="872" alt="hw22" src="https://github.com/user-attachments/assets/9b55c898-5828-45c3-9bac-fcebc29f5d75" />
<img width="1585" height="817" alt="hw21" src="https://github.com/user-attachments/assets/f03909a8-73b6-4abb-820a-7094620b876f" />
* **雙狀態 PWM 調變（亮／暗時間分配）：** 由 `pwm` 訊號可見，在每個固定週期內高低準位交替切換，並隨 `upbnd1`（亮起比例）與 `upbnd2`（熄滅比例）的數值互補變化，精準改變工作週期（Duty Cycle）。
* **漸變呼吸燈效果與方向反轉：** 狀態機 `state` 依序在 **`DKing`（變暗）** 與 **`BRing`（變亮）** 之間循環切換：
  * `DKing` 期間：`upbnd1` 由 `7` 線性遞減至 `0`、`upbnd2` 由 `0` 遞增至 `7`，`pwm` 逐漸變暗至全滅。
  * `BRing` 期間：到達端點後自動反轉方向，`upbnd1` 由 `0` 遞增至 `7`、`upbnd2` 由 `7` 遞減至 `0`，`pwm` 逐漸變亮至全亮。
* **亮度階級維持控制（視覺暫留）：** 由最下方的 `tick` 脈衝訊號可見，每個亮度階級都會維持一段完整時間，直到 `tick` 觸發才更新至下一階（`upbnd1` / `upbnd2` 加減 1），確保呼吸漸變平滑連續。
* **重置與邊界條件驗證（圖 2 黃線處約 `25.16 us`）：** 黃線標記處顯示系統位於 `BRing` 結束、`upbnd1 = 7` / `upbnd2 = 0`（最亮端點），確認到達頂點時能正確觸發狀態切換，無異常跳變或卡死。


