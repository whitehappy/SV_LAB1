`timescale 1ns/1ps

module tb;

parameter  CLK_PERIOD = 10;

//APB接口信号
interface APB1;
    
logic PCLK,PRESETn,PSEL,PENABLE,PWRITE,PREADY,PSLVERR;
logic [11:0] PADDR;
logic [31:0] PWDATA;
logic [31:0] PRDATA;

endinterface

//RES信号
logic [1:0] CTRL_REG;
logic [7:0] CFG_REG;
// 给 RES 信号赋固定值，消除 X 态
logic [3:0]  STATUS        = 4'b0000;
logic [5:0]  RES_PKT_LEN   = 6'd36;
logic [7:0]  RES_PKT_TYPE  = 8'h08;
logic [7:0]  RES_PAYLOAD_SUM = 8'hAB;
logic [7:0]  RES_PAYLOAD_XOR = 8'hCD;

//M2接口信号
interface M2;
    
logic pkt_mem_we_o;
logic [2:0] pkt_mem_addr_o;
logic [31:0] pkt_mem_wdata_o;

endinterface

interface IRQ;

logic done_i;
logic [2:0] ERR_FLAG;
logic [1:0] IRQ_EN_REG;
logic [1:0] IRQ_STA_REG;
logic irq_o;

endinterface

APB1 apb();
M2 m2();
IRQ irq();

apb_slave_if dut(
    .PCLK(apb.PCLK),
    .PRESETn(apb.PRESETn),
    .PSEL(apb.PSEL),
    .PENABLE(apb.PENABLE),
    .PWRITE(apb.PWRITE),
    .PADDR(apb.PADDR),
    .PWDATA(apb.PWDATA),
    .PRDATA(apb.PRDATA),
    .PREADY(apb.PREADY),
    .PSLVERR(apb.PSLVERR),

    .CTRL_REG(CTRL_REG),
    .CFG_REG(CFG_REG),

    .STATUS(STATUS),
    .RES_PKT_LEN(RES_PKT_LEN),
    .RES_PKT_TYPE(RES_PKT_TYPE),
    .RES_PAYLOAD_SUM(RES_PAYLOAD_SUM),
    .RES_PAYLOAD_XOR(RES_PAYLOAD_XOR),

    .pkt_mem_we_o(m2.pkt_mem_we_o),
    .pkt_mem_addr_o(m2.pkt_mem_addr_o),
    .pkt_mem_wdata_o(m2.pkt_mem_wdata_o),

    .done_i(irq.done_i),
    .ERR_FLAG(irq.ERR_FLAG),
    .IRQ_EN_REG(irq.IRQ_EN_REG),
    .IRQ_STA_REG(irq.IRQ_STA_REG),
    .irq_o(irq.irq_o)
);

packet_sram pkt_mem(
    .clk(apb.PCLK),
    .rst_n(apb.PRESETn),
    .wr_en(m2.pkt_mem_we_o),
    .re_en(1'b0), // 只写不读
    .wr_addr(m2.pkt_mem_addr_o),
    .rd_addr(3'b0), // 不读，所以地址无关
    .wr_data(m2.pkt_mem_wdata_o),
    .rd_data() // 不读，所以数据无关
);

initial begin
    apb.PCLK = 1'b0;
    forever #(CLK_PERIOD/2)apb.PCLK = ~apb.PCLK;
end

// APB 任务：写传输
task apb_write(input [11:0] addr, input [31:0] data);
    @(posedge apb.PCLK);
    apb.PSEL    = 1'b1;
    apb.PENABLE = 1'b0;
    apb.PWRITE  = 1'b1;
    apb.PADDR   = addr;
    apb.PWDATA  = data;

    @(posedge apb.PCLK);
    apb.PENABLE = 1'b1;

    @(posedge apb.PCLK);
    apb.PSEL    = 1'b0;
    apb.PENABLE = 1'b0;
endtask

// APB 任务：读传输
task apb_read(input [11:0] addr);
    @(posedge apb.PCLK);
    apb.PSEL    = 1'b1;
    apb.PENABLE = 1'b0;
    apb.PWRITE  = 1'b0;
    apb.PADDR   = addr;

    @(posedge apb.PCLK);
    apb.PENABLE = 1'b1;

    @(posedge apb.PCLK);
    apb.PSEL    = 1'b0;
    apb.PENABLE = 1'b0;
endtask

initial begin
    apb.PRESETn = 1'b0;
    apb.PSEL = 1'b0;
    apb.PENABLE = 1'b0;
    apb.PWRITE = 1'b0;
    apb.PADDR = 12'b0;
    apb.PWDATA = 32'b0;

    #20;
    apb.PRESETn = 1'b1;

    #20;

    apb_write(12'h040, 32'h00000001);  // addr 0
    apb_write(12'h044, 32'h00000002);  // addr 1
    apb_write(12'h048, 32'h00000003);  // addr 2
    apb_write(12'h04C, 32'h00000004);  // addr 3
    apb_write(12'h050, 32'h00000005);  // addr 4
    apb_write(12'h054, 32'h00000006);  // addr 5
    apb_write(12'h058, 32'h00000007);  // addr 6
    apb_write(12'h05C, 32'h00000008);  // addr 7


    apb_read(12'h018); // 读RES_PKT_LEN寄存器
    apb_read(12'h01C); // 读RES_PKT_TYPE寄存器
    apb_read(12'h020); // 读RES_PAYLOAD_SUM寄存器
    apb_read(12'h024); // 读RES_PAYLOAD_XOR寄存
    apb_read(12'h040);

    apb_write(12'h040, 32'h12345678);
    apb_write(12'h044, 32'h87654321);

    #20
    apb_read(12'h060);
    apb_write(12'h060, 32'h12345678);

    #50;
    apb_write(12'h00C, 32'h00000001);
    irq.done_i = 1'b1;
    #50;
    

   
    $stop;
end



endmodule