// Video buffer double port RAM
// Allowing byte and word access from the 68000

module vid_buffer (
    input  wire        clk,
    // DVI TX 8-bit port (Port A)
    input  wire        dvi_we,
    input  wire [14:0] dvi_addr,
    input  wire [7:0]  dvi_din,
    output wire [7:0]  dvi_dout,
    // 68000 16-bit port (Port B) with separate byte write enables
    input  wire        cpu_we_even, 
    input  wire        cpu_we_odd,    
    input  wire [13:0]  cpu_addr,      
    input  wire [15:0] cpu_din,
    output wire [15:0] cpu_dout
);
    reg [7:0] dvi_dout_even_q;
    reg [7:0] dvi_dout_odd_q;
    reg       dvi_sel_odd_q;

    reg [7:0] cpu_dout_even_q;
    reg [7:0] cpu_dout_odd_q;

  gfx_dpram gfx_ram_odd(
        .douta(dvi_dout_odd_q), //output [7:0] douta
        .doutb(cpu_dout_odd_q), //output [7:0] doutb
        .clka(clk), //input clka
        .ocea(1'b1), //input ocea
        .cea(1'b1), //input cea
        .reseta(1'b0), //input reseta
        .wrea(dvi_we && dvi_addr[0]), //input wrea
        .clkb(clk), //input clkb
        .oceb(1'b1), //input oceb
        .ceb(1'b1), //input ceb
        .resetb(1'b0), //input resetb
        .wreb(cpu_we_odd), //input wreb
        .ada(dvi_addr[14:1]), //input [7:0] ada
        .dina(dvi_din), //input [7:0] dina
        .adb(cpu_addr), //input [7:0] adb
        .dinb(cpu_din[7:0]) //input [7:0] dinb
    );
  
    gfx_dpram gfx_ram_even(
        .douta(dvi_dout_even_q), //output [7:0] douta
        .doutb(cpu_dout_even_q), //output [7:0] doutb
        .clka(clk), //input clka
        .ocea(1'b1), //input ocea
        .cea(1'b1), //input cea
        .reseta(1'b0), //input reseta
        .wrea(dvi_we && !dvi_addr[0]), //input wrea
        .clkb(clk), //input clkb
        .oceb(1'b1), //input oceb
        .ceb(1'b1), //input ceb
        .resetb(1'b0), //input resetb
        .wreb(cpu_we_even), //input wreb
        .ada(dvi_addr[14:1]), //input [7:0] ada
        .dina(dvi_din), //input [7:0] dina
        .adb(cpu_addr), //input [7:0] adb
        .dinb(cpu_din[15:8]) //input [7:0] dinb
    );

    // Port A (DVI-TX side): separate write and read paths
    always @(posedge clk) begin
         dvi_sel_odd_q   <= dvi_addr[0];
    end

    assign dvi_dout = dvi_sel_odd_q ? dvi_dout_odd_q : dvi_dout_even_q;

    // Port B (CPU side): separate write and read paths
    assign cpu_dout = {cpu_dout_even_q, cpu_dout_odd_q};

endmodule