`timescale 1ns/1ps
module tb_predict;
 reg clk=0; always #2.5 clk=~clk;
 reg resetn=0,valid=0,enable=0,ten=0,freeze=0;
 reg [12:0] rate;
 reg signed [11:0] trim;
 reg signed [47:0] i,q,a,b;
 wire [95:0] y;
 wire put,ready,clip,overrun;
 iza_predict dut(clk,resetn,valid,enable,ten,freeze,rate,{q,i},y,put,ready,clip,overrun,trim);
 integer f,n,h,m,r,t,sets,cycles,all;
 initial begin
   f=$fopen("b.txt","r");sets=0;all=0;
   while($fscanf(f,"%d %d %d %d %d",rate,h,r,n,trim)==5) begin
     resetn=0;ten=(h==10);freeze=r;enable=1;
     repeat(4) @(negedge clk);resetn=1;
     for(m=0;m<n;m++) begin
       t=$fscanf(f,"%d %d %d %d %d",i,q,a,b,trim);
       if(t!=5) $fatal(1,"read");
       if(ready!==(m>=50000000/rate)) $fatal(1,"warmup %d",m);
       valid=1;@(negedge clk);valid=0;
       cycles=0;
       while(!put && cycles<900) begin @(negedge clk); cycles++;end
       if(!put || cycles!=366 || clip || overrun || y!=={b,a})
         $fatal(1,"row=%d cycles=%d got=%h expected=%h",m,cycles,y,{b,a});
     end
     enable=0;valid=1;@(negedge clk);valid=0;
     while(!put) @(negedge clk);
     if(y!=={q,i}) $fatal(1,"bypass");
     sets++; all+=n;
     $display("R=%d h=%d freeze=%d n=%d max-block clocks=%d",rate,h,r,n,cycles);
   end
   if(sets!=8) $fatal(1,"sets");
   $display("PASS tb_predict %d",all);$finish;
 end
 initial #500000000 $fatal(1,"timeout");
endmodule
