class axi_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(axi_scoreboard)

  uvm_analysis_imp #(axi_seq_item, axi_scoreboard) imp;

  bit [7:0] ref_mem [bit [31:0]];  // associative array: memory on demand
  int pass_cnt, fail_cnt; 
 
 function new(string name, uvm_component parent);
         super.new(name, parent);
    endfunction

 function void build_phase(uvm_phase phase);
         super.build_phase(phase);
   imp = new("imp", this);
  endfunction

//receive every transaction from the monitor and decide what to do with it
function void write(axi_seq_item tr);
 if (tr.resp[1] == 1'b1)
     `uvm_error("SCB", $sformatf("bad resp=%0d at addr=%h", tr.resp, tr.addr))
 else if (tr.op == AXI_WRITE) save_write(tr);
 else                          check_read(tr);
endfunction

// write: store each beat in our copy
  function void save_write(axi_seq_item tr);
    bit [31:0] a;
    foreach (tr.data[i]) begin
      a = tr.beat_addr(i) & ~32'h3;                  // start of the word
      for (int b = 0; b < 4; b++)
        if (tr.strb[i][b]) ref_mem[a + b] = tr.data[i][b*8 +: 8];
    end
  endfunction

// read
  function void check_read(axi_seq_item tr);
    bit [31:0] a;
    bit [7:0]  got;
    foreach (tr.data[i])
      for (int b = 0; b < (1 << tr.size); b++) begin
        a   = tr.beat_addr(i) + b;
        got = tr.data[i][a[1:0]*8 +: 8];
        if (!ref_mem.exists(a)) continue;            // never written, skip
        if (got === ref_mem[a]) pass_cnt++;
        else begin
          fail_cnt++;
          `uvm_error("SCB", $sformatf("addr=%h expected=%h got=%h", a, ref_mem[a], got))
        end
      end
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("SCB", $sformatf("bytes passed=%0d failed=%0d", pass_cnt, fail_cnt), UVM_LOW)
    if (pass_cnt + fail_cnt == 0)
      `uvm_error("SCB", "nothing was checked")
  endfunction
endclass
