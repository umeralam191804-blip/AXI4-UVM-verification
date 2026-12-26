class axi_driver extends uvm_driver #(axi_seq_item);
     `uvm_component_utils(axi_driver)

 virtual axi_if vif;

function new(string name, uvm_component parent);
        super.new(name, parent);
   endfunction

function void build_phase(uvm_phase phase);
         super.build_phase(phase);
 if(!uvm_config_db #(virtual axi_if)::get(this , "", "vif", vif))
   `uvm_fatal("NOVIF", "interference not configure")
  endfunction
 
// reset
task run_phase(uvm_phase phase);
 vif.awvalid <= 0;
 vif.wvalid <= 0; 
 vif.bready <= 0;
 vif.arvalid <= 0; 
 vif.rready <= 0;
wait (vif.aresetn === 1);

  forever begin
      seq_item_port.get_next_item(req);
      if (req.op == AXI_WRITE) drive_write(req);
      else                     drive_read(req);
      seq_item_port.item_done();
   end
 endtask

task drive_write(axi_seq_item tr);
    // AW
    vif.awaddr  <= tr.addr;
    vif.awid    <= tr.id;
    vif.awlen   <= tr.len;
    vif.awsize  <= tr.size;
    vif.awburst <= tr.burst;
    vif.awvalid <= 1;
    do @(posedge vif.aclk); while (!vif.awready);
    vif.awvalid <= 0;


// W: send every beat
    foreach (tr.data[i]) begin
      vif.wdata  <= tr.data[i];
      vif.wstrb  <= tr.strb[i];
      vif.wlast  <= (i == tr.len);
      vif.wvalid <= 1;
      do @(posedge vif.aclk); while (!vif.wready);
    end
    vif.wvalid <= 0;
    vif.wlast  <= 0;


// B: take the response
    vif.bready <= 1;
    do @(posedge vif.aclk); while (!vif.bvalid);
    tr.resp = vif.bresp;
    vif.bready <= 0;
  endtask


 task drive_read(axi_seq_item tr);
    // AR: send the address
    vif.araddr  <= tr.addr;
    vif.arid    <= tr.id;
    vif.arlen   <= tr.len;
    vif.arsize  <= tr.size;
    vif.arburst <= tr.burst;
    vif.arvalid <= 1;
    do @(posedge vif.aclk); while (!vif.arready);
    vif.arvalid <= 0;

    // R: collect every beat
    vif.rready <= 1;
    foreach (tr.data[i]) begin
      do @(posedge vif.aclk); while (!vif.rvalid);
      tr.data[i] = vif.rdata;
      tr.resp    = vif.rresp;
    end
    vif.rready <= 0;
  endtask
endclass
  
