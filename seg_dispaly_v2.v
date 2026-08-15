// 2025年8月14日
// 2025年8月15日更新，更新内容：
// 增加为8位数码管，增加字母显示
// 数码管显示
// 两位数码管，共阴极
// 对于data_x，是要显示的数字或字母，0~9直接传入数字，字母传入ASCII，其余情况全灭

module seg_display_v2 #(
    parameter CLK_FREQ = 50_000_000, // 主时钟频率
    parameter DISPLAY_FREQ = 500 // 数码管切换频率
) (
    input clk,              // 主时钟
    input rst_n,            // 低电平复位
    input [7:0] data_1,     // 数码管个位
    input [7:0] data_2,     // 数码管十位
    input [7:0] data_3,     // 数码管百位
    input [7:0] data_4,
    input [7:0] data_5,
    input [7:0] data_6,
    input [7:0] data_7,
    input [7:0] data_8,
    output reg [7:0] seg,   // 数码管显示段码
    output reg [7:0] light_en_n   // 数码管低电平使能 [0]为个位，[1]为十位，以此类推
);

// 局部常量
localparam [31:0] cnt_MAX = CLK_FREQ / (DISPLAY_FREQ*2);

// 变量
reg [31:0] clk_cnt; // 用于分频
reg [2:0] scan_selc; // 用于选择显示的数码管，0表示个位，1表示十位


// 分频动态扫描
always @(posedge clk) begin
    if (~rst_n) begin
        clk_cnt <= 0;
        scan_selc <= 3'b000;
    end else if (clk_cnt >= cnt_MAX-1) begin
        clk_cnt <= 0;
        scan_selc <= scan_selc+1;
    end else
        clk_cnt <= clk_cnt + 1;
end

// 输出
always @(*) begin
    case (scan_selc) // 根据此时的数码管位选信号，选择输出的数据和点亮对应的数码管
        3'd0: begin seg <= num_or_ascii_to_seg(data_1); light_en_n <= 8'b11111110; end
        3'd1: begin seg <= num_or_ascii_to_seg(data_2); light_en_n <= 8'b11111101; end
        3'd2: begin seg <= num_or_ascii_to_seg(data_3); light_en_n <= 8'b11111011; end
        3'd3: begin seg <= num_or_ascii_to_seg(data_4); light_en_n <= 8'b11110111; end
        3'd4: begin seg <= num_or_ascii_to_seg(data_5); light_en_n <= 8'b11101111; end
        3'd5: begin seg <= num_or_ascii_to_seg(data_6); light_en_n <= 8'b11011111; end
        3'd6: begin seg <= num_or_ascii_to_seg(data_7); light_en_n <= 8'b10111111; end
        3'd7: begin seg <= num_or_ascii_to_seg(data_8); light_en_n <= 8'b01111111; end
        default: begin seg <= num_or_ascii_to_seg(0); light_en_n <= 8'b11111111; end
    endcase
end


// 数码管译码
// 对应关系
/*
seg[7] = dp
seg[6] = g
seg[5] = f
seg[4] = e
seg[3] = d
seg[2] = c
seg[1] = b
seg[0] = a
*/
function [7:0] num_or_ascii_to_seg;
    input [7:0] in; // 输入为数字0~9或ascii码
    if (in<=8'd9 && 8'd0<=in) begin // 若输入的是数字
        case (in)
            8'd0: num_or_ascii_to_seg = 8'H3F;
            8'd1: num_or_ascii_to_seg = 8'H06;
            8'd2: num_or_ascii_to_seg = 8'H5B;
            8'd3: num_or_ascii_to_seg = 8'H4F;
            8'd4: num_or_ascii_to_seg = 8'H66;
            8'd5: num_or_ascii_to_seg = 8'H6D;
            8'd6: num_or_ascii_to_seg = 8'H7D;
            8'd7: num_or_ascii_to_seg = 8'H07;
            8'd8: num_or_ascii_to_seg = 8'H7F;
            8'd9: num_or_ascii_to_seg = 8'H6F;
            default: num_or_ascii_to_seg = 8'H00; // 对应全灭的段码
        endcase
    end else begin
       case (in) // 若输入的是ASCII码
            "A": num_or_ascii_to_seg = 8'b01110111;
            "F": num_or_ascii_to_seg = 8'b01110001;
            default: num_or_ascii_to_seg = 8'b00000000; // 数码管全灭
       endcase 
    end
endfunction

endmodule