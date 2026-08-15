`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/08/09 15:22:34
// Design Name: 
// Module Name: top
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 顶层模块，用于连线
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module top #(
    parameter SYS_CLK_FREQ              = 50_000_000,
    parameter DEBOUNCE_MS               = 20,
    parameter LONG_PRESS_MS_NOREPEAT    = 10_000,       // 一个补丁，按10s才长按为了避免长按
    parameter LONG_PRESS_MS_REPEAT      = 1_000,
    parameter REPEAT_MS                 = 100,          // 长按后，每次脉冲信号的间隔
    parameter UART_BPS                  = 115_200,
    parameter DISPLAY_FREQ              = 500           // 数码管刷新频率
)(
    input       clk,
    input       rst_n,
    input       key_mode,
    input       key_bit0,
    input       key_bit1,
    input       key_send,
    input       rxd,

    output  wire            tdx,
    output  wire    [7:0]   light_en_n, //seg[0]~[6]=a~g, seg[7]=dp
    output  wire    [7:0]   seg
    );


//===========================================
// 例化异步复位同步释放模块
//===========================================
wire async_rst_n_sync;

async_reset_sync u_async_reset_sync(
    // 输入
    .clk(clk),
    .rst_n(rst_n),
    // 输出
    .async_rst_n_sync(async_rst_n_sync)
);


//===========================================
// 例化主状态机
//===========================================
wire tx_busy, rx_done, tx_start_pulse, disp_selc;
wire [3:0] key_press_bus;
wire [7:0] tx_data, rx_data, rx_data_disp;

main_fsm u_main_fsm(
    // 输入
    .clk(clk),
    .rst_n(async_rst_n_sync),
    .uart_tx_busy(tx_busy),
    .rx_data(rx_data),
    .rx_done(rx_done),
    .key_press_bus(key_press_bus),  // 按键总线 [0]=mode [1]=0key [2]=1key [3]=send
    // 输出
    .tx_start_pulse(tx_start_pulse),
    .tx_data(tx_data),
    .disp_selc(disp_selc),  // 0显示接收，1显示发送
    .rx_data_disp(rx_data_disp)
);


//===========================================
// 例化按键检测
//===========================================
localparam KEY_NUM_NOREPEAT = 2;
localparam KEY_NUM_REPEAT = 2;

// mode键：禁止长按重复
key_test #(
    .SYS_CLK_FREQ   (SYS_CLK_FREQ),
    .DEBOUNCE_MS    (DEBOUNCE_MS),
    .LONG_PRESS_MS  (LONG_PRESS_MS_NOREPEAT),
    .REPEAT_MS      (REPEAT_MS)    
) u_key0 (
    // 输入
    .clk            (clk),
    .rst_n          (async_rst_n_sync),
    .key_in         (~key_mode),
    // 输出
    .key_en         (key_press_bus[0])
);

// bit0与bit1：允许长按重复
key_test #(
    .SYS_CLK_FREQ   (SYS_CLK_FREQ),
    .DEBOUNCE_MS    (DEBOUNCE_MS),
    .LONG_PRESS_MS  (LONG_PRESS_MS_REPEAT),
    .REPEAT_MS      (REPEAT_MS)    
) u_key1 (
    // 输入
    .clk            (clk),
    .rst_n          (async_rst_n_sync),
    .key_in         (~key_bit0),
    // 输出
    .key_en         (key_press_bus[1])
);

key_test #(
    .SYS_CLK_FREQ   (SYS_CLK_FREQ),
    .DEBOUNCE_MS    (DEBOUNCE_MS),
    .LONG_PRESS_MS  (LONG_PRESS_MS_REPEAT),
    .REPEAT_MS      (REPEAT_MS)    
) u_key2 (
    // 输入
    .clk            (clk),
    .rst_n          (async_rst_n_sync),
    .key_in         (~key_bit1),
    // 输出
    .key_en         (key_press_bus[2])
);

// send键：禁止长按重复
key_test #(
    .SYS_CLK_FREQ   (SYS_CLK_FREQ),
    .DEBOUNCE_MS    (DEBOUNCE_MS),
    .LONG_PRESS_MS  (LONG_PRESS_MS_NOREPEAT),
    .REPEAT_MS      (REPEAT_MS)    
) u_key3 (
    // 输入
    .clk            (clk),
    .rst_n          (async_rst_n_sync),
    .key_in         (key_send),
    // 输出
    .key_en         (key_press_bus[3])
);


//===========================================
// 例化串口发送
//===========================================
uart_tx #(
    .SYS_CLK_FREQ   (SYS_CLK_FREQ),
    .UART_BPS       (UART_BPS)
) u_uart_tx (
    // 输入
    .clk            (clk),
    .rst_n          (async_rst_n_sync),
    .tx_start_pulse (tx_start_pulse),
    .tx_data        (tx_data),    
    // 输出 
    .txd            (tdx),         
    .tx_busy        (tx_busy)
);


//===========================================
// 例化串口接收
//===========================================
uart_rx #(
    .SYS_CLK_FREQ   (SYS_CLK_FREQ),
    .UART_BPS       (UART_BPS)
) u_uart_rx (
    // 输入
    .clk            (clk),
    .rst_n          (async_rst_n_sync),
    .rxd            (rxd),
    // 输出
    .rx_done_pulse  (rx_done),
    .rx_data        (rx_data),
    .frame_valid    ()
);


//===========================================
// 例化显示控制
//===========================================
wire [7:0]  data_1, data_2, data_3, data_4, data_5, data_6, data_7, data_8;

disp_ctrl u_disp_ctrl (
    // 输入
    .tx_data        (tx_data),
    .rx_data_disp   (rx_data_disp),
    .disp_selc      (disp_selc),
    // 输出
    .seg_data1       (data_1), // 数码管个位
    .seg_data2       (data_2), // 数码管十位
    .seg_data3       (data_3), // 依此类推
    .seg_data4       (data_4),
    .seg_data5       (data_5),
    .seg_data6       (data_6),
    .seg_data7       (data_7),
    .seg_data8       (data_8)
);


//===========================================
// 例化数码管驱动
//===========================================
seg_display_v2 #(
    .CLK_FREQ       (SYS_CLK_FREQ),
    .DISPLAY_FREQ   (DISPLAY_FREQ)
) u_seg_display (
    // 输入
    .clk            (clk),  
    .rst_n          (async_rst_n_sync),
    .data_1         (data_1),     // 数码管个位
    .data_2         (data_2),     // 数码管十位
    .data_3         (data_3),     // 数码管百位
    .data_4         (data_4),
    .data_5         (data_5),
    .data_6         (data_6),
    .data_7         (data_7),
    .data_8         (data_8),
    // 输出
    .seg            (seg),   // 数码管显示段码
    .light_en_n     (light_en_n)   // 数码管低电平使能
);


endmodule
