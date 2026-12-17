`timescale 1ns/1ps
module tb_registers;
 reg clk=0,rst=0; always #5 clk=~clk;
 reg aw=0,w=0,ar=0,br=0,rr=0;
 wire awr,wr,arr,bv,rv;
 reg [15:0] addr=0; reg [31:0] data=0; reg [3:0] mask=0;
 wire [31:0] r,reg0,reg1,reg3,reg15;
 iza_registers dut(.rx_status(32'ha301b00f),.rx_config(32'h0641f010),.s00_axi_aclk(clk),.s00_axi_aresetn(rst),
   .s00_axi_awaddr(addr),.s00_axi_awprot(3'b0),.s00_axi_awvalid(aw),.s00_axi_awready(awr),
   .s00_axi_wdata(data),.s00_axi_wstrb(mask),.s00_axi_wvalid(w),.s00_axi_wready(wr),
   .s00_axi_bvalid(bv),.s00_axi_bready(br),.s00_axi_araddr(addr),.s00_axi_arprot(3'b0),
   .s00_axi_arvalid(ar),.s00_axi_arready(arr),.s00_axi_rvalid(rv),.s00_axi_rready(rr),
   .s00_axi_rdata(r),.SYS_CTRL0(reg0),.ANALOG1(reg1),.DECIM3(reg3),.SPARE15(reg15));
 integer j;
 task readback(input integer k,input [31:0] expected);
   addr=k*4; ar=1; @(negedge clk); ar=0;
   repeat(3) begin
     if(!rv || arr || r!==expected) $fatal(1,"read %d %x",k,r);
     @(negedge clk);
   end
   rr=1; @(negedge clk); rr=0;
 endtask
 task store_word(input integer k,input [31:0] x,input [3:0] sel);
   addr=k*4; data=x; mask=sel;
   if(!awr || !wr) $fatal(1,"backpressure");
   aw=(k%3!=0); w=(k%3!=1);
   @(negedge clk); aw=(k%3==0); w=(k%3==1);
   @(negedge clk); aw=0; w=0; data=0; addr=0;
   repeat(3) begin
     @(negedge clk);
     if(!bv || awr || wr) $fatal(1,"response");
   end
   br=1; @(negedge clk); br=0;
 endtask
 initial begin
   repeat(3) @(negedge clk);rst=1;
   for(j=0;j<16;j++) begin
     readback(j,0);
     store_word(j,32'hdead1000+j,15);
   end
   for(j=0;j<16;j++) readback(j,32'hdead1000+j);
   store_word(1,32'hff000788,3);
   readback(1,32'hdead0788);
   if({reg0,reg1,reg3,reg15}!==128'hdead1000dead0788dead1003dead100f) $fatal(1,"map");
   store_word(1,32'h0640a810,15);
   readback(1,32'h0640a810);
   readback(11,32'h495a4303);
   readback(12,32'ha301b00f);
   readback(13,32'h0641f010);
   if(dut.SPARE11!==32'hdead100b || dut.SPARE12!==32'hdead100c || dut.SPARE13!==32'hdead100d)
     $fatal(1,"trigger registers changed");
   store_word(1,32'h06400010,15);
   readback(11,32'hdead100b);
   readback(12,32'hdead100c);
   readback(13,32'hdead100d);
   $display("PASS tb_registers"); $finish;
 end
 initial #10000 $fatal(1,"timeout");
endmodule
