module packet_sram(
    input clk,rst_n,wr_en,re_en,
    input[2:0] wr_addr,rd_addr,
    input[31:0] wr_data,
    output reg[31:0] rd_data

);

reg [31:0] mem [7:0];

always_comb begin
    if(!rst_n)begin
        integer i;
        for(i = 0; i < 8; i++)begin
            mem[i] <= 32'b0;
        end
    end
    else begin
        if(wr_en) mem[wr_addr] <= wr_data;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        rd_data <= 32'd0;
    end else if (re_en) begin
        rd_data <= mem[rd_addr];
    end
end


endmodule