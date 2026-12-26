class axi_test extends uvm_test;
  `uvm_component_utils(axi_test)

  axi_env env;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = axi_env::type_id::create("env", this);
    uvm_top.set_timeout(1ms / 1ps);    // stop if the bus hangs (Questa UVM counts in ps)
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    uvm_top.print_topology();          // print the testbench tree
  endfunction

  task run_phase(uvm_phase phase);
    axi_sequence seq;
    seq = axi_sequence::type_id::create("seq");

    phase.raise_objection(this);       // "I'm busy, don't stop"
    seq.start(env.agt.sqr);            // runs body() of your sequence
    #100ns;                            // let the last read reach the scoreboard
    phase.drop_objection(this);        // "I'm done"
  endtask
endclass
