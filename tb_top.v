`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/08/10 10:28:50
// Design Name: 
// Module Name: tb_top
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


// tb_top.v — 顶层整合测试（参数覆盖版，仿真跑得快）
// RX: PC(rxd) -> uart_rx -> main_fsm -> 数码管二进制显示
// TX: 按键 -> key_debounce -> main_fsm -> uart_tx -> tdx
//
// 仿真加速：SYS_CLK_FREQ 压到 5MHz（事件少 10 倍，且 115200 波特率下每位仍有 43 周期，可靠）
//            DEBOUNCE_MS 压到 1ms，DISPLAY_FREQ 提到 2000（缩短等待）
// 上板用 top.v 默认值，这些覆盖不生效。
module tb_top;
localparam CLK_PERIOD_NS = 1000;         // 1MHz
localparam BAUD_NS       = 104_167;        // 9600波特率
localparam KEY_HOLD_NS   = 2_500_000;   // 按键保持时间，须大于 DEBOUNCE_MS(=1ms)
reg clk;
reg rst_n;
reg key_mode;
reg key_bit0;
reg key_bit1;
reg key_send;
reg rxd;
wire tdx;
wire [7:0] light_en_n;
wire [7:0] seg;
integer fail_cnt;
reg [7:0] rx_byte;
// ===== 仿真参数覆盖（上板用 top.v 默认值） =====
top #(
    .SYS_CLK_FREQ           (1_000_000),
    .DEBOUNCE_MS            (1),
    .LONG_PRESS_MS_NOREPEAT (10_000),   // 保持默认，短按不触发
    .LONG_PRESS_MS_REPEAT   (1_000),
    .REPEAT_MS              (100),
    .UART_BPS               (9600), // 一起降，时钟才压得动
    .DISPLAY_FREQ           (2_000)
) dut (
    .clk        (clk),
    .rst_n      (rst_n),
    .key_mode   (key_mode),
    .key_bit0   (key_bit0),
    .key_bit1   (key_bit1),
    .key_send   (key_send),
    .rxd        (rxd),
    .tdx        (tdx),
    .light_en_n (light_en_n),
    .seg        (seg)
);
// 时钟 1MHz（必须和 SYS_CLK_FREQ 覆盖值一致）
always #(CLK_PERIOD_NS/2) clk = ~clk;
// 按键任务：sel 0=mode 1=bit0 2=bit1 3=send
task press_key(input [1:0] sel);
    begin
        case (sel)
            2'd0: key_mode = 1'b1;
            2'd1: key_bit0 = 1'b1;
            2'd2: key_bit1 = 1'b1;
            2'd3: key_send = 1'b1;
            default: ;
        endcase
        #(KEY_HOLD_NS);
        key_mode = 1'b0; key_bit0 = 1'b0; key_bit1 = 1'b0; key_send = 1'b0;
        #(KEY_HOLD_NS);
    end
endtask
// PC -> FPGA：发一帧到 rxd
task uart_send_byte(input [7:0] data);
    integer i;
    begin
        rxd = 1'b1;
        #(BAUD_NS);
        rxd = 1'b0;
        #(BAUD_NS);
        for (i = 0; i < 8; i = i + 1) begin
            rxd = data[i];
            #(BAUD_NS);
        end
        rxd = 1'b1;
        #(BAUD_NS);
    end
endtask
// FPGA -> PC：从 tdx 收一帧
task uart_receive_byte(output [7:0] data);
    integer i;
    begin
        data = 8'h00;
        @(negedge tdx);
        #(BAUD_NS/2);
        for (i = 0; i < 8; i = i + 1) begin
            #(BAUD_NS);
            data[i] = tdx;
        end
        #(BAUD_NS);
    end
endtask
// 读数码管显示：8 位二进制，每位一个数码管，对齐扫描周期采样
task check_display(input [7:0] expected, input integer tnum);
    integer d;
    reg [7:0] got;
    begin
        wait (light_en_n[0] == 1'b0);
        for (d = 0; d < 8; d = d + 1) begin
            got[d] = (seg == 8'h06) ? 1'b1 : (seg == 8'h3F ? 1'b0 : 1'bx);
            if (d < 7) wait (light_en_n[d+1] == 1'b0);
        end
        wait (light_en_n[0] == 1'b0);
        if (got !== expected) begin
            $display("FAIL T%0d: display=%02h (%08b), exp=%02h", tnum, got, got, expected);
            fail_cnt = fail_cnt + 1;
        end else
            $display("PASS T%0d: display=%02h", tnum, got);
    end
endtask
// 长按：按下保持 hold_ns 再释放（释放后等去抖）
task hold_key(input [1:0] sel, input integer hold_ns);
    begin
        case(sel)
            2'd0: key_mode = 1'b1;
            2'd1: key_bit0 = 1'b1;
            2'd2: key_bit1 = 1'b1;
            2'd3: key_send = 1'b1;
        endcase
        #(hold_ns);
        key_mode = 1'b0; key_bit0 = 1'b0; key_bit1 = 1'b0; key_send = 1'b0;
        #(KEY_HOLD_NS);   // 释放后等去抖稳定
    end
endtask
initial begin
    clk = 0; rst_n = 0;
    key_mode = 0; key_bit0 = 0; key_bit1 = 0; key_send = 0;
    rxd = 1'b1;
    fail_cnt = 0;
    rx_byte = 8'h00;
    #100;
    rst_n = 1;
    #100;
    $display("== T1: reset, display=00 ==");
    check_display(8'h00, 1);
    $display("== T2: PC sends A5, display=A5 ==");
    uart_send_byte(8'hA5);
    check_display(8'hA5, 2);
    $display("== T3: mode key -> PRE_SEND, display=00 (tx_data) ==");
    press_key(2'd0);
    check_display(8'h00, 3);
    $display("== T4: compose A5 via bit keys (LSB first) ==");
    press_key(2'd2); // bit0 = 1
    press_key(2'd1); // bit1 = 0
    press_key(2'd2); // bit2 = 1
    press_key(2'd1); // bit3 = 0
    press_key(2'd1); // bit4 = 0
    press_key(2'd2); // bit5 = 1
    press_key(2'd1); // bit6 = 0
    press_key(2'd2); // bit7 = 1
    check_display(8'hA5, 4);
    $display("== T5: send key, UART TX should be A5 ==");
    fork
        uart_receive_byte(rx_byte);
        press_key(2'd3);
    join
    if (rx_byte == 8'hA5)
        $display("PASS T5: uart tx = %02h", rx_byte);
    else begin
        $display("FAIL T5: uart tx = %02h, exp A5", rx_byte);
        fail_cnt = fail_cnt + 1;
    end
    $display("== T6: after send, back to RECEIVE, display cleared ==");
    #(20_000);
    check_display(8'h00, 6);
    $display("== T7: PC sends 3C, display=3C (loop again) ==");
    uart_send_byte(8'h3C);
    check_display(8'h3C, 7);

    // T8: 长按 bit1 2s → 重复输入多个 1 → 满 8 位 → 0xFF
    $display("== T8: hold bit1 2s, long-press repeat, display should be FF ==");
    press_key(2'd0);            // 进 compose
    check_display(8'h00,8);       // 确认清零
    hold_key(2'd2, 2_000_000_000);  // 长按 bit1 2s
    check_display(8'hFF,8);
    press_key(2'd3);            // 发送掉输入的全1，自动进入接收模式


    // T9: 长按 mode 2s 应只 toggle 一次，不会循环切换
    hold_key(2'd0, 2_000_000_000);  // 长按 mode 2s，进入PRE_SEND模式
    press_key(2'd0);                // 短按一次 → 应该回到 RECEIVE
    press_key(2'd2);                // 在 RECEIVE 按 bit1 应无效
    check_display(8'h00,9);           // 若 repeat 生效,这里会显示 01 → FAIL
   
    if (fail_cnt == 0)
        $display("ALL TESTS PASS");
    else
        $display("%0d TEST(S) FAILED", fail_cnt);
    $finish;
end
endmodule
