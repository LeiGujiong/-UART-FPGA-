`timescale 1ns/1ps

module tb_main_fsm;

parameter CLK_PERIOD = 20;  // 50MHz

reg        clk, rst_n;
reg        uart_tx_busy;
reg  [7:0] rx_data;
reg        rx_done;
reg  [3:0] key_press_bus;   // [0]=mode [1]=0key [2]=1key [3]=send
wire       tx_start_pulse;
wire [7:0] tx_data;
wire       disp_selc;       // 0=show rx 1=show tx
wire [7:0] rx_data_disp;

main_fsm uut (
    .clk            (clk),
    .rst_n          (rst_n),
    .uart_tx_busy   (uart_tx_busy),
    .rx_data        (rx_data),
    .rx_done        (rx_done),
    .key_press_bus  (key_press_bus),
    .tx_start_pulse (tx_start_pulse),
    .tx_data        (tx_data),
    .disp_selc      (disp_selc),
    .rx_data_disp   (rx_data_disp)
);

initial clk = 1'b0;
always #(CLK_PERIOD/2) clk = ~clk;

// monitor single-cycle pulse
always @(posedge tx_start_pulse)
    $display("[%0t] tx_start_pulse rising edge", $time);

// press key, keep one clock, sync to clk
task press_key(input [3:0] keys);
begin
    @(posedge clk); #1;
    key_press_bus = keys;
    @(posedge clk); #1;
    key_press_bus = 4'b0000;
    @(posedge clk); #1;   // settle，等待稳定
end
endtask

// receive one frame, rx_done keep one clock
task rx_frame(input [7:0] data);
begin
    @(posedge clk); #1;
    rx_data = data;
    rx_done = 1'b1;
    @(posedge clk); #1;
    rx_done = 1'b0;
    rx_data = 8'd0;
end
endtask

initial begin
    rst_n          = 1'b0;
    key_press_bus  = 4'b0000;
    rx_data        = 8'd0;
    rx_done        = 1'b0;
    uart_tx_busy   = 1'b0;

    repeat(3) @(posedge clk); #1;
    rst_n = 1'b1;
    repeat(2) @(posedge clk); #1;
    $display("[%0t] reset released", $time);

    // ===== T1: RECEIVE mode, load display =====
    $display("== T1: rx_frame A5 ==");
    rx_frame(8'hA5);
    $display("   rx_data_disp=%h (exp A5)  disp_selc=%b (exp 0)", rx_data_disp, disp_selc);

    // ===== T2: mode key -> PRE_TX, tx_data cleared =====
    $display("== T2: mode key -> PRE_TX ==");
    press_key(4'b0001);
    $display("   disp_selc=%b (exp 1)  tx_data=%h (exp 0)", disp_selc, tx_data);

    // ===== T3: 0/1 key set tx_data =====
    $display("== T3: 0 key and 1 key ==");
    press_key(4'b0010);
    $display("   after 0 key: tx_data=%h", tx_data);
    press_key(4'b0100);
    $display("   after 1 key: tx_data=%h", tx_data);

    // ===== T3.5: rx during PRE_TX should be ignored =====
    $display("== T3.5: rx ignored in PRE_TX ==");
    rx_frame(8'hFF);
    $display("   after rx FF in PRE_TX: rx_data_disp=%h (exp unchanged)", rx_data_disp);

    // ===== T4: send key -> tx_start_pulse =====
    $display("== T4: send key ==");
    press_key(4'b1000);
    $display("   after send: disp_selc=%b (exp 1)  tx_start_pulse=%b", disp_selc, tx_start_pulse);

    // ===== T5: uart_tx_busy high then low -> back to RECEIVE, clear =====
    $display("== T5: tx done ==");
    uart_tx_busy = 1'b1;
    repeat(3) @(posedge clk); #1;
    uart_tx_busy = 1'b0;
    repeat(2) @(posedge clk); #1;
    $display("   tx done: disp_selc=%b (exp 0)  rx_data_disp=%h (exp 0)", disp_selc, rx_data_disp);

    // ===== T6: receive new data after back to RECEIVE =====
    $display("== T6: rx_frame 3C ==");
    rx_frame(8'h3C);
    $display("   rx_data_disp=%h (exp 3C)", rx_data_disp);

    repeat(2) @(posedge clk); #1;
    $display("== simulation done ==");
    $finish;
end

endmodule