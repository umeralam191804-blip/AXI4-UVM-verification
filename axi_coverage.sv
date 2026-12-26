class axi_coverage extends uvm_subscriber #(axi_seq_item);
  `uvm_component_utils(axi_coverage)

  axi_seq_item tr;

  covergroup cg_axi;
    option.per_instance = 1;

    cp_op    : coverpoint tr.op;
    cp_id    : coverpoint tr.id    { bins id[]  = {[0:15]}; }
    cp_addr  : coverpoint tr.addr  { bins low   = {[32'h000:32'h3FF]};
                                     bins mid   = {[32'h400:32'hBFF]};
                                     bins high  = {[32'hC00:32'hFFF]}; }
    cp_len   : coverpoint tr.len   { bins one   = {0};
                                     bins short_b = {[1:3]};
                                     bins med_b   = {[4:15]};
                                     bins long_b  = {[16:255]}; }
    cp_size  : coverpoint tr.size  { bins b1 = {0}; bins b2 = {1}; bins b4 = {2}; }
    cp_burst : coverpoint tr.burst { bins fixed = {0}; bins incr = {1}; bins wrap = {2}; }
    cp_resp  : coverpoint tr.resp  { bins okay = {0}; bins slverr = {2}; }

    x_burst_size   : cross cp_burst, cp_size;
    x_op_burst_len : cross cp_op, cp_burst, cp_len {
      // AXI doesn't allow these, so don't count them
      ignore_bins wrap_one   = binsof(cp_burst.wrap)  && binsof(cp_len.one);
      ignore_bins wrap_long  = binsof(cp_burst.wrap)  && binsof(cp_len.long_b);
      ignore_bins fixed_long = binsof(cp_burst.fixed) && binsof(cp_len.long_b);
    }
  endgroup

  // strobes change on every beat, so they are sampled per beat
  covergroup cg_strb with function sample(bit [3:0] s);
    option.per_instance = 1;
    cp_strb : coverpoint s { bins full = {15}; bins partial = {[1:14]}; }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg_axi  = new();
    cg_strb = new();
  endfunction

  // called for every item the monitor sends
  function void write(axi_seq_item t);
    tr = t;
    cg_axi.sample();
    if (t.op == AXI_WRITE)
      foreach (t.strb[i]) cg_strb.sample(t.strb[i]);
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("COV", $sformatf("axi=%0.1f%% strb=%0.1f%%",
              cg_axi.get_inst_coverage(), cg_strb.get_inst_coverage()), UVM_LOW)
  endfunction
endclass
