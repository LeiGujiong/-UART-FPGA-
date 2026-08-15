`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/08/09 14:26:03
// Design Name: 
// Module Name: async_reset_sync
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 异步复位同步释放
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module async_reset_sync(
    input           clk,
    input           rst_n,
    output  wire    async_rst_n_sync
    );

reg rst_n_d0, rst_n_d1;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
       rst_n_d0 <= 1'b0;
       rst_n_d1 <= 1'b0; 
    end else begin
        rst_n_d0 <= 1'b1;
        rst_n_d1 <= rst_n_d0;
    end
end

assign async_rst_n_sync = rst_n_d1;

endmodule
