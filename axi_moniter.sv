class axi_monitor extends uvm_monitor;
  `uvm_component_utils(axi_monitor)

  virtual axi_if vif;
  uvm_analysis_port #(axi_seq_item) ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if (!uvm_config_db #(virtual axi_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "interface not configured")
  endfunction

  // wait for reset to finish, then watch writes and reads together
  task run_phase(uvm_phase phase);
    wait (vif.aresetn === 1);
    fork
      forever watch_write();
      forever watch_read();
    join
  endtask

  // monitor one write transaction
  task watch_write();
    axi_seq_item tr;

    // AW
    do @(posedge vif.aclk); while (!(vif.awvalid && vif.awready));
    tr = axi_seq_item::type_id::create("tr");
    tr.op    = AXI_WRITE;
    tr.addr  = vif.awaddr;
    tr.id    = vif.awid;
    tr.len   = vif.awlen;
    tr.size  = vif.awsize;
    tr.burst = vif.awburst;
    tr.data  = new[tr.len + 1];
    tr.strb  = new[tr.len + 1];

    // W
    foreach (tr.data[i]) begin
      do @(posedge vif.aclk); while (!(vif.wvalid && vif.wready));
      tr.data[i] = vif.wdata;
      tr.strb[i] = vif.wstrb;
      if (vif.wlast !== (i == tr.len))
        `uvm_error("MON", "wlast is wrong on this beat")
    end

    // B
    do @(posedge vif.aclk); while (!(vif.bvalid && vif.bready));
    tr.resp = vif.bresp;

    ap.write(tr);
  endtask

  // monitor one read transaction
  task watch_read();
    axi_seq_item tr;

    // AR
    do @(posedge vif.aclk); while (!(vif.arvalid && vif.arready));
    tr = axi_seq_item::type_id::create("tr");
    tr.op    = AXI_READ;
    tr.addr  = vif.araddr;
    tr.id    = vif.arid;
    tr.len   = vif.arlen;
    tr.size  = vif.arsize;
    tr.burst = vif.arburst;
    tr.data  = new[tr.len + 1];

    // R
    foreach (tr.data[i]) begin
      do @(posedge vif.aclk); while (!(vif.rvalid && vif.rready));
      tr.data[i] = vif.rdata;
      if (i == 0 || vif.rresp != 0) tr.resp = vif.rresp;  // keep any error
    end

    ap.write(tr);
  endtask
endclass


 

  
  
      

  


