# HW3：Breathing LED Board Implementation（PWM 呼吸燈實體開發板上傳）

## 1. 需求規格 (Specification)

### 基本題功能
* **雙狀態 PWM 調變 (`LED_ON` / `LED_OFF`)**：透過有限狀態機（FSM）交替切換高低準位輸出（`pwm_out`），在固定 PWM 週期（`PWM_PERIOD`）內精準分配亮起時間（`on_time`）與熄滅時間（`off_time`）。
* **漸變呼吸燈效果**：亮度階數（`duty_level`）從最暗（`0`）線性遞增至最亮（`DUTY_STEPS = 100`），到達頂點後自動反轉方向（`direction`），再線性遞減回最暗，形成平滑的呼吸循環。
* **視覺暫留維持控制 (`HOLD_CYCLES`)**：每個亮度階級維持 `HOLD_CYCLES = 4` 個完整 PWM 週期後才更新至下一階，確保人眼在實體 LED 上能觀察到連續且無閃爍的明暗漸變。
* 
## 2. 系統分析與架構拆解 (Functional Breakdown)

依照 Top-Down 設計方法，將實體系統從「開發板實體層（Board Level）」一路拆解至「暫存器傳輸層（RTL Sub-modules）」：

```text
                [ FPGA 實體呼吸燈系統 (Board + RTL Top: pwm_fsm) ]
               /              |                |                \
     [實體硬體約束層]    [時間參數運算]    [核心狀態機]      [多層級計數與控制]
       /         \         /      \            |            /       |        \
 [100MHz時脈] [I/O腳位] [on_time] [off_time] [LED_ON/OFF] [on/off] [hold_cnt] [duty/dir]
```

**I/O 埠、硬體方塊圖與實體腳位配置 (Block Diagram & Pinout)**

```text
                    +---------------------------------------+
   clk (Pin Y9)  -->|                                       |--> pwm_out (Pin T22)
   rst (Pin P16) -->|          entity: pwm_fsm              |--> on_counter_out (內部觀測)
                    |                                       |--> off_counter_out (內部觀測)
  Generic (實體版):  |  [Timing Calc] -> [FSM] -> [Counters] |--> hold_counter_out (內部觀測)
  - CLK_FREQ = 100,000,000                                  |--> duty_level_out (內部觀測)
  - DUTY_STEPS = 100                                        |
  - HOLD_CYCLES = 4                                         |
                    +---------------------------------------+
```

**有限狀態機 (FSM State Diagram)**

```text
               [ rst = '1' (按下 P16) ]
                         |
                         v
          +-----------------------------+
          |           LED_OFF           | <-- pwm_out = '0' (LED 熄滅)
          |     (off_counter 計數中)     |     當 duty_level = 0 時停留於此
          +-----------------------------+
             ^                       |
             |                       | off_time = 0 或
   on_time = 0 或                    | off_counter 計滿 (且 on_time > 0)
 on_counter 計滿 (且 off_time > 0)   v
          +-----------------------------+
          |           LED_ON            | <-- pwm_out = '1' (LED 點亮)
          |      (on_counter 計數中)     |     當 duty_level = 100 時停留於此
          +-----------------------------+
```
