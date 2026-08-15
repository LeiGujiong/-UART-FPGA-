`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/08/07 11:06:29
// Design Name: 
// Module Name: main_fsm
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 实现PC和FPGA半双工交互的主状态机
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module main_fsm(
    input           clk,
    input           rst_n,
    input           uart_tx_busy,
    input   [7:0]   rx_data,
    input           rx_done,
    input   [3:0]   key_press_bus,  // 按键总线 [0]=mode [1]=0key [2]=1key [3]=send

    output  reg         tx_start_pulse,
    output  reg [7:0]   tx_data,
    output  reg         disp_selc,  // 0显示接收，1显示发送
    output  reg [7:0]   rx_data_disp
);

//===========================================
// 局部常量
//===========================================
// 状态机定义
localparam RECEIVE = 2'b00;
localparam PRE_SEND = 2'b01;
localparam SEND = 2'b10;


//===========================================
// FSM（1）状态机转换与保留前一状态
//===========================================
reg [1:0] curt_state, next_state, prev_state;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        curt_state <= RECEIVE;
        prev_state <= RECEIVE;
    end else begin
        curt_state <= next_state;
        prev_state <= curt_state;
    end
end


//===========================================
// FSM（2）新状态生成
//===========================================
wire send_rece_shift    = key_press_bus[0];
wire bit_0              = key_press_bus[1];
wire bit_1              = key_press_bus[2];
wire send               = key_press_bus[3];

always @(*) begin
    next_state = curt_state; // 默认值
    case (curt_state)
        RECEIVE     :   if (send_rece_shift) next_state = PRE_SEND;
        PRE_SEND    :   begin
            if (send)
                next_state = SEND;
            else if (send_rece_shift)
                next_state = RECEIVE;
        end
        SEND        :   next_state = RECEIVE;
        default     :   next_state = RECEIVE;
    endcase
end


//===========================================
// FSM（3）输出
//===========================================
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        disp_selc <= 1'b0; // 显示接收到的数据
        rx_data_disp <= 8'd0;
        tx_data <=8'd0;
        tx_start_pulse <= 1'b0;
    end else
        case (curt_state)
            RECEIVE     :   begin
                disp_selc <= 1'b0; // 标志位，显示接收到的数据
                tx_start_pulse <= 1'b0;
                if (rx_done)
                    rx_data_disp <= rx_data; // 只在收到帧时装载 
                else if (prev_state != RECEIVE)
                    rx_data_disp <= 8'd0;
            end
            PRE_SEND    :   begin
                disp_selc <= 1'b1; // 标志位，显示预发送的数据
                if (prev_state == RECEIVE) tx_data <= 8'd0; // 清空预发送数据
                if (bit_0) tx_data <= {tx_data[6:0], 1'b0};
                else if (bit_1) tx_data <= {tx_data[6:0], 1'b1};
            end
            SEND        :   begin
                tx_start_pulse <= 1'b1;
            end 
        endcase
end



endmodule
