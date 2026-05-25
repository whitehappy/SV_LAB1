module apb_slave_if(
    input PCLK,PRESETn,PSEL,PENABLE,PWRITE,
    input [11:0] PADDR,
    input [31:0] PWDATA,
    output logic [31:0] PRDATA,
    output PREADY,
    output PSLVERR,

    //CSR寄存器写 CTRL/CFG寄存器
    output reg [1:0] CTRL_REG,
    output reg [7:0] CFG_REG,

    //CSR寄存器读 STATUS/RES_*寄存器
    input [3:0] STATUS,
    input [5:0] RES_PKT_LEN,
    input [7:0] RES_PKT_TYPE,
    input [7:0] RES_PAYLOAD_SUM,
    input [7:0] RES_PAYLOAD_XOR,

    //PKT_MEN写接口（送M2）
    output pkt_mem_we_o,
    output reg [2:0] pkt_mem_addr_o,
    output reg [31:0] pkt_mem_wdata_o,

    //IRQ寄存器
    input done_i,
    input [2:0] ERR_FLAG,
    output reg [1:0] IRQ_EN_REG,
    output [1:0] IRQ_STA_REG,
    output irq_o
);


typedef enum  { 
    IDLE,
    SETUP,
    ACCESS
 } APB_State;

 APB_State Apb_State;

reg enable_o;
reg start_o;
reg algo_mode_o;
reg [3:0]type_mask_o;

logic done_irq_en_o;
logic err_irq_en_o;
logic done_irq;
logic err_irq;
logic length_error;
logic type_error;
logic chk_error;

reg RO_JUDGE;

assign PREADY = 1'b1;

wire busy = STATUS[0];
wire done = STATUS[1];

wire is_csr     = (PADDR[11:6] == 6'b000000);       // 0x00~0x3F
wire is_pkt_mem = (PADDR[11:6] == 6'b000001) && (PADDR[5:0] <= 6'h1C);       // 0x40~0x5C
wire valid_addr = is_csr | is_pkt_mem;             // 合法=1

assign PSLVERR = ~valid_addr | RO_JUDGE | (is_pkt_mem & busy);

assign CTRL_REG[0]   = enable_o;
assign CTRL_REG[1]   = start_o;
assign CFG_REG[0]    = algo_mode_o;
assign CFG_REG[7:4]  = type_mask_o;
assign IRQ_EN_REG[0] = done_irq_en_o; 
assign IRQ_EN_REG[1] = err_irq_en_o; 
assign IRQ_STA_REG[0] = done_irq;
assign IRQ_STA_REG[1] = err_irq;
assign irq_o = done_irq | err_irq;

assign pkt_mem_we_o    = PSEL & PENABLE & PWRITE & is_pkt_mem & ~busy;
assign csr_we_o        = PSEL & PENABLE & PWRITE & is_csr & ~busy;

always_comb begin
    RO_JUDGE = 1'b0;
    if (PSEL & PENABLE && is_csr && PWRITE) begin
        case(PADDR[5:0])
            6'h08,6'h18,6'h1C,6'h20,6'h24: RO_JUDGE = 1'b1;
            default: RO_JUDGE = 1'b0;
        endcase
    end
end

always_ff @(posedge done_i) begin
    if(done_irq_en_o) done_irq <= 1'b1;
    if(err_irq_en_o && (ERR_FLAG[2:0] != 3'b000)) err_irq <= 1'b1;
end

always_ff @(posedge PCLK) begin
    if(done_irq | err_irq)begin
        done_irq <= 1'b0;
        err_irq <= 1'b0;
    end
end


always_ff @(posedge PCLK or negedge PRESETn) begin
    if(!PRESETn)begin
        enable_o   <= 1'b0;
        start_o    <= 1'b0;
        algo_mode_o<= 1'b1;
        type_mask_o<= 4'b1111;       
        done_irq_en_o <= 1'b0;
        err_irq_en_o <= 1'b0;
        pkt_mem_addr_o <= 3'b000;
        pkt_mem_wdata_o<= 32'b0;
        Apb_State <= IDLE;
    end
    else begin
        if(PSEL && PENABLE)  Apb_State <= ACCESS;
        else if(PSEL && ~PENABLE) Apb_State <= SETUP;
        else Apb_State <= IDLE;
    end
end

always_ff @(posedge csr_we_o) begin
    case(PADDR[5:0])
        6'h00: enable_o <= PWDATA[0];
        6'h04: begin
            algo_mode_o <= PWDATA[0];
            type_mask_o <= PWDATA[7:4];
        end
        6'h0C: begin
            done_irq_en_o <= PWDATA[0];
            err_irq_en_o <= PWDATA[1];
        end
    endcase
end

always_ff @(posedge pkt_mem_we_o) begin
    pkt_mem_addr_o <= PADDR[4:2]; // 4字节对齐
    pkt_mem_wdata_o <= PWDATA;
end


always_comb begin
    case(Apb_State)
        ACCESS: begin
            case(PWRITE)
                1'b0: begin
                    if(is_csr)
                    begin
                        case(PADDR[5:0])
                            6'h00: PRDATA = {30'b0, CTRL_REG};
                            6'h04: PRDATA = {24'b0, CFG_REG};
                            6'h08: PRDATA = {28'b0, STATUS};
                            6'h18: PRDATA = {26'b0, RES_PKT_LEN};
                            6'h1C: PRDATA = {24'd0, RES_PKT_TYPE};
                            6'h20: PRDATA = {24'd0, RES_PAYLOAD_SUM};
                            6'h24: PRDATA = {24'd0, RES_PAYLOAD_XOR};
                            default: PRDATA = 32'd0;
                        endcase
                    end
                    else if (is_pkt_mem) begin
                            PRDATA = 32'd0;
                    end
                    // 读操作，数据在时钟上升沿通过PRDATA输出
                end
            endcase
        end
    endcase
end


endmodule