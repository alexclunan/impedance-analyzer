`timescale 1ns/1ps
module tb_cic;
 reg clk=0,rst=0,cv=0;
 always #2.5 clk=~clk;
 reg [15:0] rate=1000;
 wire cr,dv,dr;
 wire signed [47:0] y;
 modulator_chain_cic_compiler_0_0 dut(
  .aclk(clk),.aresetn(rst),.s_axis_config_tdata(rate),.s_axis_config_tvalid(cv),
  .s_axis_config_tready(cr),.s_axis_data_tdata(32'h08000000),.s_axis_data_tvalid(1'b1),
  .s_axis_data_tready(dr),.m_axis_data_tdata(y),.m_axis_data_tvalid(dv));
 integer k,n,t,last;
 longint signed base;
 initial begin
   repeat(10) @(negedge clk); rst=1;
   for(k=0;k<4;k++) begin
    if(k>0) begin
      rate=1000<<k; cv=1;
      do @(posedge clk); while(!cr);
      @(negedge clk); cv=0;
    end
    n=0; t=0;last=0;
    while(n<14) begin
     @(negedge clk); t++;
     if(dv) begin n++;
      if(n==14) begin
       $display("R=%d dt=%d y=%d",rate,t-last,y);
       if(t-last!=rate || y<=0 || $isunknown(y)) $fatal(1,"CIC rate or DC");
       if(k==0) base=y;
       if(y!=base) $fatal(1,"CIC gain");
      end
      last=t;
     end
    end
   end
   $display("PASS tb_cic"); $finish;
 end
 initial #2000000 $fatal(1,"timeout");
endmodule
