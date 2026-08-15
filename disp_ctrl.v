//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/08/08 12:26:29
// Design Name: 
// Module Name: disp_ctrl
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 显示控制器，根据不同的状态，将需要显示的数据发给数码管驱动模块
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
module disp_ctrl (
    input       [7:0]   tx_data,
    input       [7:0]   rx_data_disp,
    input               disp_selc,

    // 注意！虽然是组合逻辑，但是always中赋值必须是reg类型
    output  reg [7:0]   seg_data1, // 数码管个位
    output  reg [7:0]   seg_data2, // 数码管十位
    output  reg [7:0]   seg_data3, // 依此类推
    output  reg [7:0]   seg_data4,
    output  reg [7:0]   seg_data5,
    output  reg [7:0]   seg_data6,
    output  reg [7:0]   seg_data7,
    output  reg [7:0]   seg_data8
);

always @(*) begin
    case (disp_selc)
        1'b0    :   begin // 显示串口接收的数据
            seg_data1   =   rx_data_disp[0];
            seg_data2   =   rx_data_disp[1];
            seg_data3   =   rx_data_disp[2];
            seg_data4   =   rx_data_disp[3];
            seg_data5   =   rx_data_disp[4];
            seg_data6   =   rx_data_disp[5];
            seg_data7   =   rx_data_disp[6];
            seg_data8   =   rx_data_disp[7];
        end
        1'b1    :   begin // 显示预发送的数据
            seg_data1   =   tx_data[0];
            seg_data2   =   tx_data[1];
            seg_data3   =   tx_data[2];
            seg_data4   =   tx_data[3];
            seg_data5   =   tx_data[4];
            seg_data6   =   tx_data[5];
            seg_data7   =   tx_data[6];
            seg_data8   =   tx_data[7];
        end 
        default :   begin 
            seg_data1   =   8'd0;
            seg_data2   =   8'd0;
            seg_data3   =   8'd0;
            seg_data4   =   8'd0;
            seg_data5   =   8'd0;
            seg_data6   =   8'd0;
            seg_data7   =   8'd0;
            seg_data8   =   8'd0;
        end 
    endcase
end

// 也可以考虑用assgin写法
// 类似 assign seg_data1 = disp_selc ? tx_data[0] : rx_data_disp[0];
// 写8条


endmodule