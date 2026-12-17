`timescale 1ns/1ps
module tb_integrity;
 reg clk=0,resetn=0; always #2.5 clk=~clk;
 reg [31:0] reg3=0; reg [3:0] rr=0,cr=0; reg [7:0] dr=0;
 wire [3:0] rv,cv; wire [7:0] dv,epoch; wire last,busy,fault,done;
 wire [15:0] tap,rw; wire [12:0] rate; wire [4:0] gain; wire [9:0] count;
 iza_reload dut(clk,resetn,reg3,rr,cr,dr,1'b0,resetn,rv,cv,dv,tap,last,rw,rate,gain,busy,fault,done,count,epoch);
 reg [3:0] valid=0; reg [255:0] data=0; wire [255:0] frame; wire fire;
 wire [15:0] errors; iza_align align(clk,resetn,1'b0,valid,data,frame,fire,errors);
 reg [4:0] g; reg [95:0] iq; wire [95:0] out; wire strobe,clip;
 iza_normalize norm(clk,resetn,1'b1,g,iq,out,strobe,clip);
 integer n[4],cfg[4],rc[8],i,k,t,tx;
 function integer value(input integer j);
   // 999 words including negative taps, sum exactly 262144
   value=(j==998)? 6656 : (j%2 ? -256 : 768);
 endfunction
 task command(input [1:0] op,input [15:0] d,input [12:0] r);
   reg3={~reg3[31],r,op,d};repeat(6) @(negedge clk);
 endtask
 always @(negedge clk) begin
   rr<=$urandom; cr<=$urandom; dr<=$urandom;
 end
 always @(posedge clk) if(resetn) begin
   for(i=0;i<4;i++) begin
     if(rv[i] && rr[i]) begin
       if($signed(tap)!=value(n[i]) || last!=(n[i]==998)) $fatal(1,"tap %d %d",i,n[i]);
       n[i]++;
     end
     if(cv[i] && cr[i]) begin
       if(n[i]!=999) $fatal(1,"early config");
       cfg[i]++;
     end
   end
   for(i=0;i<8;i++) if(dv[i] && dr[i]) begin
     if(rw!=4000 || cfg[i/2]!=1) $fatal(1,"rate");
     rc[i]++;
   end
 end
 initial begin
   for(k=0;k<4;k++) begin n[k]=0;cfg[k]=0;end
   for(k=0;k<8;k++) rc[k]=0;
   repeat(8) @(negedge clk);resetn=1;
   g=18; iq={-48'sd37,48'sd37}; repeat(4) @(negedge clk);
   if(out!=={-48'sd592,48'sd592} || clip) $fatal(1,"scale");
   g=23; repeat(4) @(negedge clk);if(out!=={-48'sd19,48'sd19}) $fatal(1,"round");
   g=18; iq={48'h800000000000,48'h7fffffffffff}; repeat(4) @(negedge clk);
   if(!clip || out!==iq) $fatal(1,"clip");
   g=24; iq={-48'sd38,48'sd38};repeat(4) @(negedge clk);
   if(out!=={-48'sd10,48'sd10} || clip) $fatal(1,"round 24");
   valid=3;data=256'h4321; @(negedge clk); valid=12;data={128'h5678,128'hffff};
   @(negedge clk); if(!fire || frame!=={128'h5678,128'h4321}) $fatal(1,"skew");
   valid=0;@(negedge clk);valid=7;@(negedge clk);valid=0;
   repeat(40) begin @(negedge clk); if(fire) $fatal(1,"partial"); end
   if(errors!=1) $fatal(1,"missing error");
   valid=15; @(negedge clk); if(!fire) $fatal(1,"no recovery"); valid=0;
   command(1,0,0);
   for(k=0;k<999;k++) command(2,value(k),0);
   command(3,0,4000);
   wait(done || fault); @(negedge clk);
   if(fault || epoch!=1 || gain!=18 || rate!=4000) $fatal(1,"commit %d %d",fault,gain);
   for(k=0;k<4;k++) if(n[k]!=999 || cfg[k]!=1) $fatal(1,"count");
   for(k=0;k<8;k++) if(rc[k]!=1) $fatal(1,"CIC count");
   command(1,0,0);command(2,12,0);command(3,0,0);
   if(!fault || busy || epoch!=1) $fatal(1,"short upload");
   $display("PASS tb_integrity"); $finish;
 end
 initial #150000 $fatal(1,"timeout");
endmodule
