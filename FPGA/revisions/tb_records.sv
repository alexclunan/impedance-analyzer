`timescale 1ns/1ps
module tb_records;
 reg clk=0;
 always #2.5 clk=~clk;
 reg [4:0] gain;
 reg signed [47:0] i,q,a,b;
 wire [95:0] y;
 wire valid,clip;
 iza_normalize dut(clk,1'b1,1'b1,gain,{q,i},y,valid,clip);
 integer f,n;
 initial begin
    f=$fopen("a.txt","r");n=0;
    while($fscanf(f,"%d %d %d %d %d",gain,i,q,a,b)==5) begin
      repeat(4) @(negedge clk);
      if(y!=={b,a} || clip || !valid) $fatal(1,"row %d",n);
      n++;
    end
    if(n!=13312) $fatal(1,"count %d",n);
    $display("PASS tb_records %d",n);$finish;
 end
endmodule
