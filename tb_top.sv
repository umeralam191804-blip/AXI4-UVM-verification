`timescale 1ns/1ps
module tb_top;
  import uvm_pkg::*;
  import axi_pkg::*;
  `include "uvm_macros.svh"

  logic aclk = 0;
  logic aresetn = 0;
  always #5 aclk = ~aclk;              // 100 MHz clock

  axi_if vif (.aclk(aclk), .aresetn(aresetn));

  axi_slave dut (
    .aclk(aclk), .aresetn(aresetn),
    // AW
    .awaddr(vif.awaddr), .awid(vif.awid), .awlen(vif.awlen), .awsize(vif.awsize),
    .awburst(vif.awburst), .awvalid(vif.awvalid), .awready(vif.awready),
    // W
    .wdata(vif.wdata), .wstrb(vif.wstrb), .wlast(vif.wlast),
    .wvalid(vif.wvalid), .wready(vif.wready),
    // B
    .bid(vif.bid), .bresp(vif.bresp), .bvalid(vif.bvalid), .bready(vif.bready),
    // AR
    .araddr(vif.araddr), .arid(vif.arid), .arlen(vif.arlen), .arsize(vif.arsize),
    .arburst(vif.arburst), .arvalid(vif.arvalid), .arready(vif.arready),
    // R
    .rdata(vif.rdata), .rid(vif.rid), .rresp(vif.rresp), .rlast(vif.rlast),
    .rvalid(vif.rvalid), .rready(vif.rready)
  );

  // reset
  initial begin
    repeat (5) @(posedge aclk);
    aresetn <= 1;
  end

  // give the interface to UVM, then start the test
  initial begin
    uvm_config_db #(virtual axi_if)::set(null, "*", "vif", vif);
    run_test("axi_test");
  end
endmodule