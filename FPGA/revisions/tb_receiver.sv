`timescale 1ns/1ps
module tb_receiver;
 reg clk=0,ctrl=0,rst=0;
 always #2.5 clk=~clk;
 always #5 ctrl=~ctrl;
 wire [15:0] c0,c1,c2,c3;
 wire [63:0] p0,p1,p2,p3;
 wire valid;wire [31:0] status,cmd,active_config;
 reg [31:0] word=0;
 iza_receiver dut(clk,rst,ctrl,c0,16'd40,16'd40,16'd40,16'd40,
  word,32'd0,32'd1,1'b0,c0,c1,c2,c3,p0,p1,p2,p3,valid,status,cmd,active_config);
 integer n,i;
 task send(input [1:0] op,input [15:0] a);
   word={~word[31],13'd0,op,a}; repeat(8) @(negedge clk);
 endtask
 initial begin
   repeat(30) @(negedge clk); rst=1;
   repeat(5000) @(negedge clk);
   // A real upload exercises all four archived FIR instances and their READY ports.
   send(1,0);
   for(i=0;i<999;i++) send(2,i<512 ? 16'd8192 : 16'd0);
   send(3,0);
   wait(dut.committed || dut.fault);
   if(dut.fault || dut.gain_log!=22) $fatal(1,"reload");
   // Shorten only the startup holdoff for this IP wiring smoke test.
   repeat(12000) @(negedge clk);
   dut.settling=0;
   n=0;
   repeat(8000) begin
     @(negedge clk);
     if(valid) begin
       n++;
       if(p0!==p1 || p1!==p2 || p2!==p3) $fatal(1,"skew");
     end
   end
   if(status[31:24]!==8'ha3 || active_config!==32'd126976) $fatal(1,"snapshot %x %x",status,active_config);
   if(n<6 || dut.unhealthy || !cmd[0]) $fatal(1,"invalid %d %x",n,status);
   $display("PASS tb_receiver");$finish;
 end
 initial #600000 $fatal(1,"timeout");
endmodule
