`timescale 1ns/1ps
// 2^22 is the coefficient sum in fir_300Hz_R1000.coe. The archived
// programmable CIC already scales the four supported rates internally.
module iza_normalize(
 input wire clk,resetn,valid, input wire [4:0] gain_log,
 input wire [95:0] iq, output reg [95:0] result, output reg strobe,clip
);
 // With 999 signed 16-bit taps, the largest legal power of two is
 // 2^24. Shift to a common scale with two guard bits, then round
 // half away from zero. Split the barrel shifter for 200 MHz.
 reg [2:0] pipe;
 wire [4:0] shift=5'd24-gain_log;
 wire [1:0] saturated;
 genvar j;
 generate for(j=0;j<2;j=j+1) begin: axis
   wire signed [47:0] x=iq[j*48+:48];
   reg signed [54:0] lo;
   reg [1:0] hi;
   reg signed [71:0] shifted;
   reg signed [69:0] rounded;
   assign saturated[j]=!( (&rounded[69:47]) || !(|rounded[69:47]) );
   always @(posedge clk) begin
     lo<=x<<<shift[2:0];
     hi<=shift[4:3];
     shifted<=lo<<<{hi,3'b000};
     rounded<=(shifted+(shifted[71] ? 72'sd1 : 72'sd2))>>>2;
     result[j*48+:48]<=saturated[j] ? {rounded[69],{47{~rounded[69]}}} : rounded[47:0];
   end
 end endgenerate
 always @(posedge clk) begin
   pipe<=resetn ? {pipe[1:0],valid} : 3'b0;
   strobe<=resetn && pipe[2];
   clip<=resetn && pipe[2] && |saturated;
 end
endmodule

// A missing or repeated channel is never paired with the next sample.
// Allow up to 15 clocks of skew, well under the minimum 1000-clock period.
module iza_align(
 input wire clk,resetn,clear,
 input wire [3:0] valid, input wire [255:0] polar,
 output reg [255:0] frame, output reg strobe,
 output reg [15:0] errors
);
 reg [3:0] held,delayed,age;
 reg discard;
 wire [3:0] rise=valid & ~delayed;
 integer k;
 always @(posedge clk) begin
   strobe<=0;
   delayed<=valid;
   if(!resetn || clear) begin
     held<=0; age<=0; discard<=0;
     if(!resetn) begin errors<=0; delayed<=0; end
   end else if(discard) begin
     if(&age) discard<=0;
     age<=age+1'b1;
   end else if(|(held & rise) || (&age && !(&(held | rise)))) begin
     if(!(&errors)) errors<=errors+1'b1;
     discard<=1; held<=0; age<=0;
   end else begin
     for(k=0;k<4;k=k+1) if(rise[k]) frame[64*k+:64]<=polar[64*k+:64];
     if(&(held|rise)) begin strobe<=1; held<=0; age<=0; end
     else if(|(held|rise)) begin age<=age+1'b1; held<=held|rise; end
   end
 end
endmodule
