// 串口发送模块设计
module uart_tx #(
    parameter   SYS_CLK_FREQ = 50_000_000,  // 时钟频率
    parameter   UART_BPS = 115_200          // 串口波特率
)(
    input              clk,
    input              rst_n,
    input              tx_start_pulse,    // 启动发送（上层给一个脉冲）
    input      [7:0]   tx_data,     // 待发送的数据
    output reg         txd,         // 串行输出
    output reg         tx_busy      // 忙标志：正在发送中，别塞新数据
);

// 局部常量
localparam BAUD_CNT_MAX = SYS_CLK_FREQ/UART_BPS;
// 状态机定义
localparam IDLE     = 4'b0000;
localparam START    = 4'b0001;
localparam DATA     = 4'b0010;
localparam STOP     = 4'b0100;

//===========================================
// 异步复位同步释放
//===========================================
reg rst_n_d0, rst_n_d1;
wire rst_n_sync;        // 异步复位同步释放信号

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin // 复位
        rst_n_d0 <= 1'b0;
        rst_n_d1 <= 1'b0;
    end else begin
        rst_n_d0 <= 1'b1;
        rst_n_d1 <= rst_n_d0;
    end
end

assign rst_n_sync = rst_n_d1;


//===========================================
// FSM（1）状态机转换
//===========================================
reg [3:0] curt_state, next_state;

always @(posedge clk or negedge rst_n_sync) begin
    if (!rst_n_sync) begin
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
        IDLE    :   if (tx_start_pulse) next_state = START;
        START   :   next_state = DATA;
        DATA    :   if (bit_cnt == 4'd8 && baud_cnt >= BAUD_CNT_MAX-1) next_state = STOP;
        STOP    :   if (baud_cnt >= BAUD_CNT_MAX-1) next_state = IDLE;
        default :   next_state = IDLE;
    endcase 
end


//===========================================
// FSM（3）输出与计时器
//===========================================
reg [7:0] tx_shift; // 位移寄存器
always @(posedge clk or negedge rst_n_sync) begin
    if (!rst_n_sync) begin
        bit_cnt <= 4'd0;
        baud_cnt <= 12'd0;
        tx_busy <= 1'b0;
        txd <= 1'b1;
    end else begin
        tx_busy <= 1'b1; // 默认输出忙碌
        case (curt_state)
            IDLE    :   begin
                bit_cnt <= 4'd0;
                baud_cnt <= 12'd0;
                txd <= 1'b1; // 空闲时输出高电平
                tx_busy <= 1'b0; // 只有IDLE状态下输出不忙碌
            end
            START   :   begin
                tx_shift <= tx_data; // 将tx_data加载到移位寄存器
                txd <= 1'b0; // 起始位为一个持续的低电平
            end 
            DATA    :   begin
                if (baud_cnt    >= BAUD_CNT_MAX-1) begin 
                    baud_cnt    <= 12'd0;
                    bit_cnt     <= bit_cnt + 1;
                    tx_shift    <= {1'b0, tx_shift[7:1]};   // 右移，高位补0
                    txd         <= tx_shift[0];             // 输出最低位
                end else begin
                    baud_cnt    <= baud_cnt + 1;

                end
            end
            STOP    :   begin
                txd <= 1'b1; // 终止位为高电平
                if (baud_cnt >= BAUD_CNT_MAX-1) 
                    baud_cnt <= 12'd0;
                else
                    baud_cnt <= baud_cnt + 1;
            end
        endcase
    end
end



endmodule