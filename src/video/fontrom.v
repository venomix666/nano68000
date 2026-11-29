module fontrom(clk, adr, data);
	input clk;
	input [11:0] adr;
	output reg [7:0] data; 
	(* syn_ramstyle = "block_ram" *) reg [7:0] fontmem [0:4095];
	initial begin
        $readmemh("fontrom_8bit.hex", fontmem);
    end
	always @(posedge clk) begin
        data <= fontmem[adr];
    end
endmodule
