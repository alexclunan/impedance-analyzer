// Four synchronous AFE channels. Generated cores come from modulator_chain.xpr.zip.
// Reuse the identical I and Q multiplier / CIC IP definitions for both paths.
`timescale 1ns/1ps
module iza_receiver(
 input wire clk,resetn,ctrl_clk,
 input wire [15:0] adc,fcw0,fcw1,fcw2,fcw3,
 input wire [31:0] reg3,analog,trigger_cmd,
 input wire overflow,
 output wire [15:0] cos0,cos1,cos2,cos3,
 output wire [63:0] polar0,polar1,polar2,polar3,
 output wire valid,output reg [31:0] status,output wire [31:0] qualified_cmd,
 output reg [31:0] active_config
);
 wire [63:0] fcws={fcw3,fcw2,fcw1,fcw0};
 wire [63:0] cosines;
 assign {cos3,cos2,cos1,cos0}=cosines;
 wire [3:0] rr,cr,rv,cv,miss,extra,invalid,fir_drop,iq_error,clip,polar_valid;
 wire [7:0] dr,dv,epoch;
 wire [15:0] tap,rate_word,errors;
 wire [12:0] rate;
 wire [4:0] gain_log;
 wire [9:0] count;
 wire busy,fault,committed,last;
 wire [255:0] raw;
 wire [3:0] fir_valid;
 // The archived FIR has no reset port. Retain its gain through a pipe
 // reset, but the CICs return to R=1000. Never reuse a half-loaded frame.
 reg [3:0] por=0;
 always @(posedge clk) por<={por[2:0],1'b1};
 wire [12:0] loaded_rate;
 wire reload_error=|miss || |extra || (!resetn && busy);
 iza_reload loader(clk,por[3],reg3,rr,cr,dr,reload_error,resetn,rv,cv,dv,tap,last,
                   rate_word,loaded_rate,gain_log,busy,fault,committed,count,epoch);
 assign rate=loaded_rate;
 // Control crosses from a slower clock. Accept two equal snapshots.
 // Relearn after any tone, PGA, enable, reset-toggle or harmonic count change.
 (* ASYNC_REG="TRUE" *) reg [81:0] meta,stable;
 reg [81:0] old,settings;
 always @(posedge clk) begin
    meta<={fcws,analog[17:0]};stable<=meta;old<=stable;
    if(!resetn) settings<=0; else if(old==stable) settings<=stable;
 end
 // A trim change slews phase without invalidating the five-block history.
 (* ASYNC_REG="TRUE" *) reg [11:0] trim_meta,trim_sync;
 reg [11:0] trim_prev,trim;
 always @(posedge clk) begin
   trim_meta<=analog[31:20]; trim_sync<=trim_meta; trim_prev<=trim_sync;
   if(!resetn) trim<=0;
   else if(trim_prev==trim_sync) trim<=trim_prev;
 end
 reg relearn;
 always @(posedge clk) relearn<=!resetn || (settings[81:18]!=old[81:18]) || (settings[8:0]!=old[8:0]) ||
              (settings[10]!=old[10]);
 reg [10:0] settling;
 wire settling_now=(settling!=0) || busy || committed;
 always @(posedge clk)
   if(!resetn || busy || committed) settling<=1004;
   else if(&fir_valid && settling!=0) settling<=settling-1'b1;

 wire [3:0] pclip,overrun,learned;
 genvar c;
 generate for(c=0;c<4;c=c+1) begin: channel
   wire [31:0] osc;
   wire [63:0] mixed;
   wire [1:0] dc_valid,dc_ready;
   wire [95:0] dc,fir,norm,clean;
   wire fr,nv,put;
   modulator_chain_dds_compiler_0_0 dds(.aclk(clk),
     .s_axis_config_tdata(fcws[16*c+:16]),.s_axis_config_tvalid(1'b1),
     .m_axis_data_tdata(osc),.m_axis_data_tvalid(),.event_pinc_invalid(invalid[c]));
   assign cosines[16*c+:16]=osc[15:0];
   // Register the ADC and its matching reference together at each mixer.
   // Both legs move by one clock. Keep the original DAC timing.
   (* equivalent_register_removal="no", DONT_TOUCH="TRUE" *) reg [15:0] adc_q;
   reg [31:0] osc_q;
   always @(posedge clk) begin adc_q<=adc; osc_q<=osc; end
   for(genvar j=0;j<2;j=j+1) begin: mixer
     modulator_chain_mult_gen_0_0 mul(.CLK(clk),.A(adc_q),.B(osc_q[j*16+:16]),.P(mixed[j*32+:32]));
     modulator_chain_cic_compiler_0_0 decimate(.aclk(clk),.aresetn(resetn),
       .s_axis_config_tdata(rate_word),.s_axis_config_tvalid(dv[2*c+j]),.s_axis_config_tready(dr[2*c+j]),
       .s_axis_data_tdata(mixed[j*32+:32]),.s_axis_data_tvalid(1'b1),.s_axis_data_tready(dc_ready[j]),
       .m_axis_data_tdata(dc[j*48+:48]),.m_axis_data_tvalid(dc_valid[j]));
   end
   assign iq_error[c]=^dc_valid || !(&dc_ready);
   assign fir_drop[c]=(&dc_valid) && !fr;
   modulator_chain_fir_compiler_0_0 filter_core(.aclk(clk),
     .s_axis_data_tvalid(&dc_valid),.s_axis_data_tdata(dc),.s_axis_data_tready(fr),
     .s_axis_reload_tdata(tap),.s_axis_reload_tvalid(rv[c]),.s_axis_reload_tready(rr[c]),
     .s_axis_reload_tlast(last),.s_axis_config_tdata(8'b0),.s_axis_config_tvalid(cv[c]),
     .s_axis_config_tready(cr[c]),.event_s_reload_tlast_missing(miss[c]),
     .event_s_reload_tlast_unexpected(extra[c]),.m_axis_data_tdata(fir),.m_axis_data_tvalid(fir_valid[c]));
   iza_normalize normalize(clk,resetn,fir_valid[c] && !settling_now,gain_log,fir,norm,nv,clip[c]);
   iza_predict cancel(clk,resetn && !settling_now && !relearn,nv,
     settings[4+c],settings[8],settings[9],rate,norm,clean,put,learned[c],pclip[c],overrun[c],trim);
   modulator_chain_cordic_0_0 polar(.aclk(clk),.s_axis_cartesian_tdata(clean),
     .s_axis_cartesian_tvalid(put),.m_axis_dout_tdata(raw[64*c+:64]),.m_axis_dout_tvalid(polar_valid[c]));
 end endgenerate
 wire [255:0] frame;
 wire send;
 iza_align align(clk,resetn,settling_now,polar_valid,raw,frame,send,errors);
 assign {polar3,polar2,polar1,polar0}=frame;
 reg [15:0] clips;
 reg data_error;
 always @(posedge clk) begin
   if(!resetn) begin clips<=0; data_error<=0; end
   else begin
     if((|clip || |pclip) && !(&clips)) clips<=clips+1'b1;
     if(!settling_now && (|iq_error || |fir_drop || |invalid || |overrun)) data_error<=1;
   end
 end
 wire unhealthy=fault || data_error || |errors || |clips || overflow;
 assign valid=send && !settling_now && !fault && !data_error;
 wire ready=resetn && !settling_now && !relearn && (&learned) && !unhealthy;
 // Stable snapshot mailbox from processing clock to the GPIO read clock.
 reg [31:0] snapshot=0,config_word=0;
 reg toggle=0,ack=0;
 (* ASYNC_REG="TRUE" *) reg [1:0] to_ctrl=0,to_rx=0,ok=0;
 always @(posedge clk) begin
   to_rx<={to_rx[0],ack};
   if(to_rx[1]==toggle) begin
     config_word<={trim,rate[12:4],settings[10:0]};
     case(settings[17:16])
       1: snapshot<={clips,errors};
       2: snapshot<={epoch,1'b0,count,rate};
       default: snapshot<={8'ha3,epoch,gain_log,settling_now,|clips,|errors,overflow,
                         data_error,fault,busy,learned[3:0]};
     endcase
     toggle<=~toggle;
   end
 end
 always @(posedge ctrl_clk) begin
    to_ctrl<={to_ctrl[0],toggle};
    if(to_ctrl[1]!=ack) begin status<=snapshot; active_config<=config_word; ack<=to_ctrl[1]; end
    ok<={ok[0],ready};
 end
 // Do not replay an old rising fire edge when readiness returns.
 assign qualified_cmd={trigger_cmd[31:1],trigger_cmd[0] && ok[1]};
endmodule
