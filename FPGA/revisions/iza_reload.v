// Replacement for fir_coeff_loader in the revised receiver. One pending
// bit per independent AXIS slave. RAM address advances only after all accepts.
`timescale 1ns/1ps
module iza_reload(
 input wire clk, resetn, input wire [31:0] reg3,
 input wire [3:0] reload_ready, config_ready, input wire [7:0] cic_ready,
 input wire ip_error, input wire pipe_up,
 output reg [3:0] reload_valid, config_valid, output reg [7:0] cic_valid,
 output reg [15:0] tap, output wire last, output reg [15:0] rate_word,
 output reg [12:0] rate, output reg [4:0] gain_log,
 output wire busy, output reg fault, output reg committed,
 output reg [9:0] count, output reg [7:0] epoch
);
 // REG3 is bundled data. The source holds it until the next PS transaction.
 (* ASYNC_REG="TRUE" *) reg sync1,sync2;
 reg prev;
 reg [30:0] payload;
 always @(posedge clk) begin
    sync1<=reg3[31]; sync2<=sync1; prev<=sync2; payload<=reg3[30:0];
 end
 wire cmd=prev^sync2;
 wire [1:0] op=payload[17:16];
 wire [12:0] requested=payload[30:18];
 wire valid_rate=requested==0 || requested==1000 || requested==2000 ||
                 requested==4000 || requested==8000;
 reg signed [25:0] sum;
 wire power2=(sum>0) && ((sum & (sum-26'sd1))==0);
 function [4:0] exponent;
    input [24:0] value;
    integer i;
    begin
      exponent=0;
      for(i=0;i<25;i=i+1) if(value[i]) exponent=i;
    end
 endfunction
 (* ram_style="block" *) reg [15:0] ram[0:998];
 reg [9:0] index;
 reg [4:0] next_gain;
 reg [15:0] watchdog;
 reg [2:0] state;
 localparam IDLE=0,FETCH=1,SEND=2,CONFIGURE=3,RATE=4,DONE=5,CHECK=6;
 reg gain_ok;
 assign busy=state!=IDLE;
 assign last=index==998;
 wire [3:0] left=reload_valid & ~reload_ready;
 wire [3:0] cfg_left=config_valid & ~config_ready;
 wire [7:0] rate_left=cic_valid & ~cic_ready;
 // Keep the synchronous read off the write pointer for BRAM inference.
 always @(posedge clk) begin
    if(resetn && cmd && !busy && op==2 && count<999) ram[count]<=payload[15:0];
    if(state==FETCH) tap<=ram[index];
 end
 always @(posedge clk) begin
    committed<=0;
    if(!resetn) begin
      state<=IDLE; count<=0; index<=0; sum<=0; fault<=0; epoch<=0;
      reload_valid<=0; config_valid<=0; cic_valid<=0; watchdog<=0;
      rate<=1000; rate_word<=0; gain_log<=22; next_gain<=22;
    end else begin
      if(!pipe_up) rate<=1000;
      if(ip_error || (busy && cmd) || &watchdog) fault<=1;
      watchdog<=busy && !(&watchdog) ? watchdog+1'b1 : 0;
      case(state)
        IDLE: if(cmd) case(op)
          1: begin count<=0; sum<=0; end
          2: if(count<999) begin
             count<=count+1'b1; sum<=sum+$signed(payload[15:0]);
          end else fault<=1;
          3: if(count!=999 || !valid_rate || fault || !pipe_up) fault<=1;
             else begin
               rate_word<={3'b0,requested}; next_gain<=exponent(sum[24:0]);
               gain_ok<=power2; index<=0; state<=CHECK;
             end
          default: ;
        endcase
        CHECK: if(gain_ok && !fault && pipe_up) state<=FETCH;
               else begin fault<=1; state<=IDLE; end
        FETCH: begin reload_valid<=4'hf; state<=SEND; end
        SEND: begin
          reload_valid<=left;
          if(!(|left)) begin
            if(last) begin config_valid<=4'hf; state<=CONFIGURE; end
            else begin index<=index+1'b1; state<=FETCH; end
          end
        end
        CONFIGURE: begin
          config_valid<=cfg_left;
          if(!(|cfg_left)) begin
            if(rate_word!=0 && rate_word!=rate) begin cic_valid<=8'hff; state<=RATE; end
            else state<=DONE;
          end
        end
        RATE: begin
          cic_valid<=rate_left;
          if(!(|rate_left)) begin rate<=rate_word[12:0]; state<=DONE; end
        end
        DONE: begin
          gain_log<=next_gain; state<=IDLE; count<=0; sum<=0;
          committed<=1; epoch<=epoch+1'b1;
        end
        default: fault<=1;
      endcase
    end
 end
endmodule
