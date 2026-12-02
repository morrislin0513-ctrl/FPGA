# HW2：PWM 呼吸燈控制器 (PWM Breathing LED Controller)

## 1. 需求規格

### 基本題功能
* **雙狀態 PWM 調變 (`LED_ON` / `LED_OFF`)**：透過有限狀態機（FSM）交替切換高低準位輸出（`pwm_out`），在固定 PWM 週期（`PWM_PERIOD`）內精準分配亮起時間（`on_time`）與熄滅時間（`off_time`）。
* **漸變呼吸燈效果**：亮度階數（`duty_level`）能從最暗（`0`）線性遞增至最亮（`DUTY_STEPS = 100`），到達頂點後自動反轉方向（`direction`），再線性遞減回最暗，形成平滑的呼吸循環。
* **視覺暫留維持控制 (`HOLD_CYCLES`)**：每個亮度階級均維持 `HOLD_CYCLES = 4` 個完整 PWM 週期後才更新至下一階，確保人眼可清晰觀察到平滑的明暗漸變過程。
  
## 2. 系統分析與架構拆解 (Functional Breakdown)

依照 Top-Down 設計方法，將頂層模組 `pwm_fsm` 拆解為四個核心功能子模組：

```text
          [ PWM 呼吸燈控制器系統 (Top: pwm_fsm) ]
             /            |            |           \
   [時間參數運算]    [核心狀態機]  [多層級計數器]  [亮度方向控制]
      /      \            |         /    |    \       /      \
[on_time] [off_time] [LED_ON/OFF] [on] [off] [hold] [duty_level] [direction]
```

**I/O 埠與硬體方塊圖 (Block Diagram)**

```text
               +---------------------------------------+
  clk (1-bit) -->|                                       |--> pwm_out (1-bit)
  rst (1-bit) -->|          entity: pwm_fsm              |--> on_counter_out (natural)
               |                                       |--> off_counter_out (natural)
  Generic:     |                                       |--> hold_counter_out (0..3)
  - CLK_FREQ = 100,000,000                             |--> duty_level_out (0..100)
  - DUTY_STEPS = 100                                   |
  - HOLD_CYCLES = 4                                    |
               +---------------------------------------+
```

**有限狀態機 (FSM State Diagram)**

```text
       [ rst = '1' ]
             |
             v
  +---------------------+
  |       LED_OFF       | <-- pwm_out = '0' | (off_counter 計數) | 當 duty_level = 0 時停留於此
  +---------------------+
     ^               |
     |               | on_counter 計滿 (且 off_time > 0)
     |               v
     |  +---------------------+
     +--|       LED_ON        | <-- pwm_out = '1' | (on_counter 計數) | 當 duty_level = 100 時停留於此
        +---------------------+
    (off_time = 0 或 on_time = 0 或 off_counter 計滿)
```
