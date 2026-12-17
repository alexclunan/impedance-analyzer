// Causal I/Q cancellation. 50 ms = 3 line periods = 10000/Rk samples.
// The phase grid is exact at all four CIC rates. The first five blocks are
// observation only. All 20 terms run even in bypass to keep latency identical.
`timescale 1ns/1ps
module iza_predict(
 input wire clk,resetn,valid,enable,ten,freeze,
 input wire [12:0] rate,input wire [95:0] iq,
 output reg [95:0] result,output reg strobe,output wire ready,
 output reg clip,output reg overrun,input wire signed [11:0] trim_mhz
);
 wire [3:0] step=rate==8000 ? 8 : rate==4000 ? 4 : rate==2000 ? 2 : 1;
 reg [1:0] lg;
 always @(posedge clk) lg<=rate==8000 ? 3 : rate==4000 ? 2 : rate==2000 ? 1 : 0;
 reg [13:0] pos,phase;
 reg [4:0] term,stage;
 reg [2:0] blocks;
 reg [95:0] sample_q;
 // Rate is constant from reset to reset. Compute the block boundary
 // early in each sample, well before history writes at stages 16 and 22.
 reg [14:0] advanced;
 reg last,update;
 always @(posedge clk) begin
   if(stage==1) advanced<={1'b0,pos}+step;
   if(stage==2) last<=advanced>=10000;
   if(stage==3) update<=last && (!freeze || blocks!=5);
 end
 assign ready=!enable || blocks==5;
 // Advance the fundamental by three cycles per 50 ms block. The
 // phase and ROM address have separate pipeline stages so that no
 // combinational modulo arithmetic feeds a block RAM address.
 reg [13:0] base,addr,sine,harmonic,following;
 // One grid tick = 1/10000 cycle. At 200 kS/s a 1 mHz offset
 // contributes 1/20000 tick per sample. Scale with the CIC divisor.
 // Accumulate once per sample, independent of the nominal Hann position.
 reg signed [16:0] fraction,delta,total;
 reg [4:0] increment;
 always @(posedge clk) begin
   delta<=$signed({{5{trim_mhz[11]}},trim_mhz}) <<< lg;
   total<=fraction+delta;
   if(!resetn) begin fraction<=0; increment<=3; end
   else if(stage==4) begin
     if(total>=17'sd20000) begin
       fraction<=total-17'sd20000; increment<=step*3+1;
     end else if(total<=-17'sd20000) begin
       fraction<=total+17'sd20000; increment<=step*3-1;
     end else begin fraction<=total; increment<=step*3; end
   end
 end
 reg [14:0] sum_phase,sum_base;
 always @(posedge clk) begin
   sum_phase<={1'b0,phase}+base;
   sum_base<={1'b0,base}+increment;
   harmonic<=sum_phase>=10000 ? sum_phase-10000 : sum_phase;
   following<=sum_base>=10000 ? sum_base-10000 : sum_base;
   sine<=phase>=2500 ? phase-2500 : phase+7500;
   if(stage==0) addr<=pos;
   if(stage==1) addr<=phase;
   if(stage==23) addr<=term[0] ? harmonic : sine;
 end
 // Registered 16-bit cosine ROM. sin(theta) = cos(theta - pi/2).
 (* rom_style="block" *) reg signed [15:0] lut[0:9999];
 initial $readmemh("iza_cos.mem",lut);
 reg signed [15:0] ref_q;
 always @(posedge clk) ref_q<=lut[addr];
 wire [95:0] cleaned;
 wire [1:0] saturated;
 genvar k;
 generate for(k=0;k<2;k=k+1) begin: lane
   iza_projection axis0(clk,stage,term,pos==0,update,lg,sample_q[48*k+:48],
                        ref_q,ten,cleaned[48*k+:48],saturated[k]);
 end endgenerate
 always @(posedge clk) begin
   strobe<=0;clip<=0;overrun<=0;
   if(!resetn) begin stage<=0; pos<=0; blocks<=0; term<=0; phase<=0; base<=0; end
   else begin
     if(valid && stage!=0) overrun<=1;
     case(stage)
       0: if(valid) begin sample_q<=iq; stage<=1; term<=0; phase<=base; end
       // Constant 366 clocks even on history updates and in bypass.
       23: if(term==19) stage<=24;
           else begin
             term<=term+1'b1;
             if(term[0]) phase<=harmonic;
             stage<=6;
           end
       24: begin
          result<=enable && ready ? cleaned : sample_q;
          clip<=enable && ready && |saturated;
          strobe<=1; stage<=0;
          if(last && blocks!=5) blocks<=blocks+1'b1;
          base<=following;
          pos<=last ? 0 : advanced[13:0];
       end
       default: stage<=stage+1'b1;
     endcase
   end
 end
endmodule

// One multiplier time-shared for Hann windowing, correlation, synthesis
// and normalization. Keep all 48 bits in the through path. Discard only
// 10 LSBs in the estimator. All signed products have explicit guard bits.
module iza_projection(
 input wire clk,input wire [4:0] stage,term,input wire first,update,
 input wire [1:0] lg,input wire signed [47:0] x,input wire signed [15:0] wave,
 input wire ten,output wire [47:0] y,output wire clipped
);
 reg signed [41:0] origin,delta,weighted,u;
 reg signed [17:0] v;
 reg signed [41:0] mul_a;
 reg signed [17:0] mul_b;
 reg signed [59:0] product,prod_d;
 reg signed [69:0] accum[0:19];
 reg signed [69:0] previous;
 reg signed [64:0] model;
 reg signed [41:0] history0[0:19],history1[0:19],history2[0:19],history3[0:19];
 reg signed [41:0] coeff[0:19];
 reg signed [41:0] a,b,c,d,e;
 wire signed [41:0] reduced=x>>>10;
 reg signed [65:0] difference;
 always @(posedge clk) difference<=$signed(x)-(model>>>5);
 assign clipped=(|difference[65:47]) && !(&difference[65:47]);
 assign y=clipped ? (difference[65] ? 48'h800000000000 : 48'h7fffffffffff) : difference[47:0];
 always @(posedge clk) begin
   // Separate the input selection from the DSP input registers.
   mul_a<=u; mul_b<=v;
   product<=mul_a*mul_b;
   prod_d<=product;
   case(stage)
     1: begin
       model<=0;
       if(first) origin<=reduced;
       delta<=first ? 0 : reduced-origin;
     end
     2: begin u<=delta;v<=18'sd32767-wave;end
     6: begin
       if(term==0) weighted<=prod_d>>>16;
       previous<=first ? 0 : accum[term];
     end
     7: begin u<=weighted;v<=wave;end
     8: begin u<=coeff[term];v<=wave;end
     11: accum[term]<=previous+prod_d;
     12: begin
       if(ten || term<16) model<=model+prod_d;
       // 4/N = 2^lg / 2500. Drop the Q15 ref and ten more
       // bits before the constant reciprocal multiplier.
       u<=$signed(accum[term])>>>(25-lg);
       v<=18'sd107374;
     end
     16: if(update) begin
       a<=prod_d>>>18; b<=history0[term]; c<=history1[term];
       d<=history2[term]; e<=history3[term];
       history0[term]<=prod_d>>>18;
       history1[term]<=history0[term]; history2[term]<=history1[term];
       history3[term]<=history2[term];
     end
     // Five phases of odd/even transposition sort, one comparator deep.
     17,19,21: begin
       if(a>b) begin a<=b;b<=a;end
       if(c>d) begin c<=d;d<=c;end
     end
     18,20: begin
       if(b>c) begin b<=c;c<=b;end
       if(d>e) begin d<=e;e<=d;end
     end
     22: if(update) coeff[term]<=c;
     default: ;
   endcase
 end
endmodule
