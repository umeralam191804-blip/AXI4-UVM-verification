typedef enum bit {AXI_READ, AXI_WRITE} axi_op_e;

class axi_seq_item extends uvm_sequence_item;

  rand axi_op_e   op;       // read or write
  rand bit [31:0] addr;     // start address
  rand bit [3:0]  id;
  rand bit [7:0]  len;      // beats = len + 1
  rand bit [2:0]  size;     // bytes per beat = 2^size
  rand bit [1:0]  burst;    // 01 = INCR
  rand bit [31:0] data[];   // one entry per beat
  rand bit [3:0]  strb[];   // one entry per beat
  rand bit full_strb;       // 1 = write all active bytes, 0 = only some
  bit [1:0]       resp;     // comes from the slave, so not rand

  constraint c_size  { size  inside {0, 1, 2}; }     // 1, 2 or 4 bytes
  constraint c_burst { burst inside {0, 1, 2}; }     // FIXED, INCR, WRAP
  constraint c_len   {
    if (burst == 2)      len inside {1, 3, 7, 15};   // WRAP: 2, 4, 8, 16 beats
    else if (burst == 0) len inside {[0:15]};        // FIXED: up to 16 beats
    else len dist {0 := 1, [1:3] :/ 2, [4:15] :/ 3, [16:63] :/ 1}; }
  constraint c_addr  {
    (addr & ((1 << size) - 1)) == 0;                 // aligned to size
    addr < 4096;
    addr + ((len + 1) << size) <= 4096; }            // stays in memory
  constraint c_data  { data.size() == len + 1;
                       strb.size() == len + 1; }
  constraint c_full  { full_strb dist {1 := 7, 0 := 3}; }
  constraint c_order { solve burst, size before len, addr; }

  `uvm_object_utils_begin(axi_seq_item)
    `uvm_field_enum(axi_op_e, op, UVM_ALL_ON)
    `uvm_field_int(addr,  UVM_ALL_ON)
    `uvm_field_int(id,    UVM_ALL_ON)
    `uvm_field_int(len,   UVM_ALL_ON)
    `uvm_field_int(size,  UVM_ALL_ON)
    `uvm_field_int(burst, UVM_ALL_ON)
    `uvm_field_array_int(data, UVM_ALL_ON)
    `uvm_field_array_int(strb, UVM_ALL_ON)
    `uvm_field_int(resp,  UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "axi_seq_item");
    super.new(name);
  endfunction

   // address of beat i
  function bit [31:0] beat_addr(int i);
    int bytes = 1 << size;
    int total = (len + 1) * bytes;
    bit [31:0] base;
    case (burst)
      0: return addr;                                // FIXED
      2: begin                                       // WRAP
        base = (addr / total) * total;
        return base + (addr - base + i * bytes) % total;
      end
      default: return addr + i * bytes;              // INCR
    endcase
  endfunction

  // runs after randomize(): strobes only on the bytes this beat uses
  function void post_randomize();
    bit [3:0] lanes;
    foreach (strb[i]) begin
      lanes   = ((1 << (1 << size)) - 1) << (beat_addr(i) % 4);
      strb[i] = full_strb ? lanes : (strb[i] & lanes);
    end
  endfunction
endclass
