# HW2：PWM 呼吸燈控制器 (PWM Breathing LED Controller)

## 1. 需求規格

### 基本題功能
* **雙狀態 PWM 調變 (`LED_ON` / `LED_OFF`)**：透過有限狀態機（FSM）交替切換高低準位輸出（`pwm_out`），在固定 PWM 週期（`PWM_PERIOD`）內精準分配亮起時間（`on_time`）與熄滅時間（`off_time`）。
* **漸變呼吸燈效果**：亮度階數（`duty_level`）能從最暗（`0`）線性遞增至最亮（`DUTY_STEPS = 100`），到達頂點後自動反轉方向（`direction`），再線性遞減回最暗，形成平滑的呼吸循環。
* **視覺暫留維持控制 (`HOLD_CYCLES`)**：每個亮度階級均維持 `HOLD_CYCLES = 4` 個完整 PWM 週期後才更新至下一階，確保人眼可清晰觀察到平滑的明暗漸變過程。

### 加分題 / 進階設計選擇
* **參數化通用架構 (`Generic`)**：將系統時脈頻率、亮度解析度與維持週期數設計為通用參數，並內建 `assert` 斷言檢查（確保 `DUTY_STEPS >= 2` 且 `PWM_PERIOD >= DUTY_STEPS`），支援在 Testbench 中將 `CLK_FREQ` 縮小為 `12000` 以加速模擬驗證。
* **無餘數誤差時間分配演算法**：計算 `on_time` 時加入餘數補償項 `((PWM_PERIOD mod DUTY_STEPS) * duty_level) / DUTY_STEPS`，消除整數除法帶來的占空比截斷誤差，並針對 `0%`（`on_time = 0`）與 `100%`（`off_time = 0`）極端狀態進行無毛刺（Glitch-free）切換處理。
* **完整內部狀態觀測埠**：額外拉出 `on_counter_out`、`off_counter_out`、`hold_counter_out` 與 `duty_level_out` 四組監控訊號，方便於模擬波形與除錯時直接讀取內部計數狀態。
## 2. 系統分析與架構拆解 (Functional Breakdown)

依照 Top-Down 設計方法，將頂層模組 `pwm_fsm` 拆解為四個核心功能子模組：
                    [ PWM 呼吸燈控制器系統 (Top: pwm_fsm) ]
               /               |                |               \
     [時間參數運算]      [核心狀態機]      [多層級計數器]     [亮度方向控制]
        /      \             |             /     |     \          /        \
  [on_time] [off_time] [LED_ON/OFF] [on_cnt] [off_cnt] [hold_cnt] [duty_level] [direction]

I/O 埠與硬體方塊圖 (Block Diagram)
                      +---------------------------------------+
   clk (1-bit)   -->|                                       |--> pwm_out (1-bit)
   rst (1-bit)   -->|           entity: pwm_fsm             |--> on_counter_out (natural)
                    |  Generic:                             |--> off_counter_out (natural)
                    |   - CLK_FREQ    = 100,000,000         |--> hold_counter_out (0..3)
                    |   - DUTY_STEPS  = 100                 |--> duty_level_out (0..100)
                    |   - HOLD_CYCLES = 4                   |
                    +---------------------------------------+

有限狀態機 (FSM State Diagram)
               [ rst = '1' ]
                     |
                     v
          +---------------------+
          |       LED_OFF       |  <-- pwm_out = '0'
          |  (off_counter 計數)  |      當 duty_level = 0 時停留於此
          +---------------------+
             |               ^
    off_time = 0 或          |   on_time = 0 或
  off_counter 計滿           |  on_counter 計滿 (且 off_time > 0)
             v               |
          +---------------------+
          |       LED_ON        |  <-- pwm_out = '1'
          |   (on_counter 計數)  |      當 duty_level = 100 時停留於此
          +---------------------+


