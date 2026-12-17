`timescale 1ns/1ps
// AXI4-Lite register bank for the original 16 x 32-bit control map.
// The address and data channels can arrive in either order.
module iza_registers(
 (* X_INTERFACE_INFO="xilinx.com:signal:clock:1.0 s00_axi_aclk CLK",
    X_INTERFACE_PARAMETER="ASSOCIATED_BUSIF S00_AXI, ASSOCIATED_RESET s00_axi_aresetn" *)
 input wire s00_axi_aclk,
 input wire [31:0] rx_status,rx_config,
 (* X_INTERFACE_INFO="xilinx.com:signal:reset:1.0 s00_axi_aresetn RST",
    X_INTERFACE_PARAMETER="POLARITY ACTIVE_LOW" *)
 input wire s00_axi_aresetn,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI AWADDR",
    X_INTERFACE_PARAMETER="PROTOCOL AXI4LITE, DATA_WIDTH 32, ADDR_WIDTH 16" *)
 input wire [15:0] s00_axi_awaddr,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI AWPROT" *)
 input wire [2:0] s00_axi_awprot,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI AWVALID" *)
 input wire s00_axi_awvalid,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI AWREADY" *)
 output wire s00_axi_awready,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI WDATA" *)
 input wire [31:0] s00_axi_wdata,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI WSTRB" *)
 input wire [3:0] s00_axi_wstrb,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI WVALID" *)
 input wire s00_axi_wvalid,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI WREADY" *)
 output wire s00_axi_wready,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI BRESP" *)
 output wire [1:0] s00_axi_bresp,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI BVALID" *)
 output reg s00_axi_bvalid,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI BREADY" *)
 input wire s00_axi_bready,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI ARADDR" *)
 input wire [15:0] s00_axi_araddr,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI ARPROT" *)
 input wire [2:0] s00_axi_arprot,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI ARVALID" *)
 input wire s00_axi_arvalid,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI ARREADY" *)
 output wire s00_axi_arready,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI RDATA" *)
 output reg [31:0] s00_axi_rdata,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI RRESP" *)
 output wire [1:0] s00_axi_rresp,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI RVALID" *)
 output reg s00_axi_rvalid,
 (* X_INTERFACE_INFO="xilinx.com:interface:aximm:1.0 S00_AXI RREADY" *)
 input wire s00_axi_rready,
 output wire [31:0] SYS_CTRL0,ANALOG1,CH_EN2,DECIM3,PKT_CFG4,
                    CH0_FA5,CH1_FA6,CH2_FA7,CH3_FA8,PHASE01_9,PHASE23_10,
                    SPARE11,SPARE12,SPARE13,SPARE14,SPARE15
);
 reg [31:0] slv_reg[0:15];
 assign {SPARE15,SPARE14,SPARE13,SPARE12,SPARE11,PHASE23_10,PHASE01_9,
         CH3_FA8,CH2_FA7,CH1_FA6,CH0_FA5,PKT_CFG4,DECIM3,CH_EN2,ANALOG1,SYS_CTRL0}
       ={slv_reg[15],slv_reg[14],slv_reg[13],slv_reg[12],slv_reg[11],slv_reg[10],
         slv_reg[9],slv_reg[8],slv_reg[7],slv_reg[6],slv_reg[5],slv_reg[4],
         slv_reg[3],slv_reg[2],slv_reg[1],slv_reg[0]};
 // A full write with ANALOG1[15:11]=10101 selects a read-only window.
 // Snapshot both mailbox words on the same AXI clock. Never alter trigger wires.
 reg [31:0] saved_health,saved_config;
 reg aw,w;
 reg [3:0] index,mask;
 reg [31:0] data;
 assign s00_axi_awready=s00_axi_aresetn && !aw && !s00_axi_bvalid;
 assign s00_axi_wready=s00_axi_aresetn && !w && !s00_axi_bvalid;
 assign s00_axi_arready=s00_axi_aresetn && !s00_axi_rvalid;
 assign s00_axi_bresp=2'b00;
 assign s00_axi_rresp=2'b00;
 integer k;
 always @(posedge s00_axi_aclk) begin
   if(!s00_axi_aresetn) begin
     aw<=0; w<=0; s00_axi_bvalid<=0; s00_axi_rvalid<=0; s00_axi_rdata<=0;
     for(k=0;k<16;k=k+1) slv_reg[k]<=0;
   end else begin
     if(s00_axi_awready && s00_axi_awvalid) begin
       aw<=1; index<=s00_axi_awaddr[5:2];
     end
     if(s00_axi_wready && s00_axi_wvalid) begin
       w<=1; data<=s00_axi_wdata; mask<=s00_axi_wstrb;
     end
     if(aw && w) begin
       aw<=0; w<=0; s00_axi_bvalid<=1;
       if(index==1) begin saved_health<=rx_status; saved_config<=rx_config; end
       for(k=0;k<4;k=k+1)
         if(mask[k]) slv_reg[index][8*k+:8]<=data[8*k+:8];
     end else if(s00_axi_bready) s00_axi_bvalid<=0;
     if(s00_axi_arready && s00_axi_arvalid) begin
       s00_axi_rvalid<=1; s00_axi_rdata<=slv_reg[s00_axi_araddr[5:2]];
       if(ANALOG1[15:11]==5'b10101) case(s00_axi_araddr[5:2])
         11: s00_axi_rdata<=32'h495a4303;
         12: s00_axi_rdata<=saved_health;
         13: s00_axi_rdata<=saved_config;
         default: ;
       endcase
     end else if(s00_axi_rready) s00_axi_rvalid<=0;
   end
 end
endmodule
