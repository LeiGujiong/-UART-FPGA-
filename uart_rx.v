// 串口接收模块设计
module uart_rx #(
    parameter   SYS_CLK_FREQ = 50_000_000,  // 时钟频率
    parameter   UART_BPS = 115_200          // 串口波特率
)(
    input               clk             , // 时钟
    input               rst_n           , // 复位
    input               rxd             , // UART接收端口
    
    output  reg         rx_done_pulse   , // UART接收完成，输出事件信号
    output  reg [7:0]   rx_data         , // UART接收到得信号
    output  reg         frame_valid        // 该帧是否有效
);
    

// 局部常量，不允许外界修改的，都用局部常量命名
localparam BAUD_CNT_MAX = SYS_CLK_FREQ/UART_BPS;    // 注意，这里是直接截断，没有小数
localparam BAUD_CNT_MID = SYS_CLK_FREQ/UART_BPS/2;  // 半个波特周期
// 状态机定义
localparam IDLE = 4'b0000;
localparam START = 4'b0001;
localparam DATA = 4'b0010;
localparam STOP = 4'b0100;


//===========================================
// 异步复位同步释放
//===========================================
reg rst_n_d0, rst_n_d1; // 用于异步复位同步释放
wire rst_n_sync;        // 异步复位同步释放信号
always @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin
        rst_n_d0 <= 1'b0;
        rst_n_d1 <= 1'b0;
    end else begin
        rst_n_d0 <= 1'b1;
        rst_n_d1 <= rst_n_d0;
    end
end

assign rst_n_sync = rst_n_d1;



//===========================================
// RXD同步 + 边沿检测
//===========================================
reg rxd_d0, rxd_d1, rxd_d2;
always @(posedge clk or negedge rst_n_sync) begin
    if (~rst_n_sync) begin
        {rxd_d2, rxd_d1, rxd_d0} <= 3'b000;
    end else begin
        rxd_d0 <= rxd;
        rxd_d1 <= rxd_d0;
        rxd_d2 <= rxd_d1;
    end
end
wire start_en = ~rxd_d1 & rxd_d2; // 下降沿检测


//===========================================
// FSM（1）状态机转换
//===========================================
reg [3:0] curt_state, next_state;
always @(posedge clk or negedge rst_n_sync) begin
    if (~rst_n_sync) begin
        curt_state <= IDLE; // 复位时只初始化当前状态
    end else
        curt_state <= next_state;
end


//===========================================
// FSM（2）新状态生成
//===========================================
reg [3:0]   bit_cnt     ;   // 接收bit数计数器
reg [11:0]  baud_cnt    ;   // 波特率计数器
always @(*) begin
    next_state = curt_state; // 默认值
    case (curt_state)
        IDLE  : if (start_en) next_state = START;
        START : begin
            if (baud_cnt >= BAUD_CNT_MID-1) begin
                if (~rxd_d2) // 对起始位的中点进行采样
                    next_state = DATA;
            end    
        end
        DATA  : begin
            if (bit_cnt >= 4'd8) 
                next_state = STOP;
        end
        STOP  : begin
            if (baud_cnt >= BAUD_CNT_MAX-1)
                next_state = IDLE;
        end
        default :   next_state = IDLE;
    endcase
end


//===========================================
// FSM（3）输出与计时器
//===========================================
always @(posedge clk or negedge rst_n_sync) begin
    if (~rst_n_sync) begin
        baud_cnt        <= 12'd0;
        bit_cnt         <= 4'd0;
        rx_done_pulse   <= 1'b0;
        rx_data         <= 8'd0;
        frame_valid     <= 1'b0;
    end else begin
        case (curt_state)
            IDLE  : begin
                rx_done_pulse <= 1'b0; // 帧接收完成标志复位
                frame_valid <= 1'b0;   // 帧有效标志复位 
            end 
            START : begin
                if (baud_cnt >= BAUD_CNT_MID-1) // 计数到中点
                    baud_cnt <= 12'd0;
                else
                    baud_cnt <= baud_cnt + 1;
            end
            DATA  : begin
                if (baud_cnt >= BAUD_CNT_MAX-1) begin
                    baud_cnt <= 12'd0;
                    rx_data <= {rxd_d2,rx_data[7:1]}; //中点采样数据
                    bit_cnt <= bit_cnt + 1;
                end else
                    baud_cnt <= baud_cnt + 1;
            end
            STOP  : begin
                bit_cnt <= 4'd0;
                if (baud_cnt >= BAUD_CNT_MAX-1) begin
                    baud_cnt <= 12'd0; // 复位计数器
                    if (rxd_d2 == 1'b1) 
                        frame_valid <= 1'b1;
                    else
                        frame_valid <= 1'b0;
                    rx_done_pulse <= 1'b1;
                end else
                    baud_cnt <= baud_cnt + 1;
            end
        endcase
    end
end

endmodule