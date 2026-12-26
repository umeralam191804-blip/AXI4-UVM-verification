class axi_sequence extends uvm_sequence #(axi_seq_item);
  `uvm_object_utils(axi_sequence)

  axi_seq_item wr, rd;

  function new(string name = "axi_sequence");
    super.new(name);
  endfunction

  task body();
    repeat (200) begin
      // write
      wr = axi_seq_item::type_id::create("wr");
      start_item(wr);
      if (!wr.randomize() with { op == AXI_WRITE; })
        `uvm_error("SEQ", "write randomization failed")
      finish_item(wr);

      // read same address
      rd = axi_seq_item::type_id::create("rd");
      start_item(rd);
      if (!rd.randomize() with { op == AXI_READ; addr == wr.addr; len == wr.len;
                           size == wr.size; burst == wr.burst; })
        `uvm_error("SEQ", "read randomization failed")
      finish_item(rd);
    end
  endtask
endclass