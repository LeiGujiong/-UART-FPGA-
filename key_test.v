
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/08/04 12:01:35
// Design Name: 
// Module Name: key_test
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 按键去抖检测；
// 当按键按下时间较长时，则进入周期性发送脉冲状态
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module key_test #(
    // 注意！参数不要为小数，例如10.5，会被截断
    parameter SYS_CLK_FREQ  = 50_000_000, // 时钟频率
    parameter DEBOUNCE_MS   = 10,         // 去抖判定时长
    parameter LONG_PRESS_MS = 500,        // 长按判定时长
    parameter REPEAT_MS     = 100         // 长按后的重复脉冲间隔
)(
    input       clk,
    input       rst_n,
    input       key_in, // 注意，默认高电平有效，如果按键为低电平有效，使用时输入需取反
    output  reg key_en
    );

// 局部变量
localparam  DEBOUNCE_CNT    = SYS_CLK_FREQ/1000 * DEBOUNCE_MS;
localparam  LONG_PRESS_CNT  = SYS_CLK_FREQ/1000 * LONG_PRESS_MS;
localparam  REPEAT_CNT      = SYS_CLK_FREQ/1000 * REPEAT_MS;

// 状态机定义
localparam  IDLE            = 3'b000;
localparam  WAIT            = 3'b001;
localparam  SINGLE_PRESS    = 3'b010;
localparam  PRESS_HOLD      = 3'b100;



//===========================================
// FSM（1）状态机转换
//===========================================
reg [2:0] curt_state, next_state;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        curt_state <= IDLE;
    end else
        curt_state <= next_state;
end


//===========================================
// 保留上一状态
//===========================================
reg [2:0] prev_state;
always @(posedge clk) begin
    if (!rst_n)
        prev_state <= IDLE;
    else
        prev_state <= curt_state;
end


//===========================================
// FSM（2）新状态生成
//===========================================
reg [31:0] press_cnt, release_cnt;
always @(*) begin
    next_state = curt_state; // 默认值，无需再写else
    case (curt_state)
        IDLE            :   if (key_in) next_state = WAIT;
        WAIT            :   if (key_in != 1'b1) 
                                next_state = IDLE;
                            else if (press_cnt >= DEBOUNCE_CNT-1)
                                next_state = SINGLE_PRESS;
        SINGLE_PRESS    :   if (release_cnt >= DEBOUNCE_CNT-1) // 松开的优先级更高
                                next_state = IDLE;
                            else if (press_cnt >= LONG_PRESS_CNT-1)
                                next_state = PRESS_HOLD;
        PRESS_HOLD      :   if (release_cnt >= DEBOUNCE_CNT-1)
                                next_state = IDLE;
        default         :   next_state = IDLE;
    endcase
end


//===========================================
// FSM（3）输出与计时器
//===========================================
reg [31:0] repeat_cnt;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        press_cnt <= 32'd0;
        release_cnt <= 32'd0;
        repeat_cnt <= 32'd0;
        key_en <= 1'b0;
    end else begin
        case (curt_state)
            IDLE            : begin
                press_cnt <= 32'd0;
                release_cnt <= 32'd0;
                repeat_cnt <= 32'd0;
                key_en <= 1'b0;
            end
            WAIT            : begin
                if (key_in) begin
                    if (release_cnt >= DEBOUNCE_CNT-1)
                        press_cnt <= 32'd0;
                    else if (press_cnt >= DEBOUNCE_CNT-1 )
                        press_cnt <= 32'd0;
                    else
                        press_cnt <= press_cnt + 1;
                end
            end
            SINGLE_PRESS    : begin
                // 刚进入此状态时输出一次脉冲
                if (prev_state == WAIT)
                    key_en <= 1'b1;
                else
                    key_en <= 1'b0;
                // 计数为判断长按或松开按键
                if (!key_in) begin
                    press_cnt <= 32'd0; // 清零按下计数器
                    if (release_cnt >= DEBOUNCE_CNT-1)
                        release_cnt <= 32'd0;
                    else
                        release_cnt <= release_cnt + 1;
                end else begin
                    release_cnt <= 32'd0; // 清零松开计数器
                    if (press_cnt >= LONG_PRESS_CNT-1)
                        press_cnt <= 32'd0;
                    else
                        press_cnt <= press_cnt + 1;
                end
            end
            PRESS_HOLD      : begin
                // 按键松开检测
                if (!key_in)
                    release_cnt <= release_cnt + 1;
                else
                    release_cnt <= 32'd0;
                // 循环输出脉冲
                if (repeat_cnt >= REPEAT_CNT-1) begin
                    repeat_cnt <= 32'd0;
                    key_en <= 1'b1;
                end else if (prev_state == SINGLE_PRESS) begin
                    key_en <= 1'b1;
                end else begin
                    repeat_cnt <= repeat_cnt + 1;
                    key_en <= 1'b0;
                end
            end
            default: begin
                
            end
        endcase
    end

end

endmodule
