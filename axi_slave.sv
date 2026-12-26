
module axi_slave #(parameter A_WIDTH  = 32, D_WIDTH  = 32, ID_WIDTH = 4, DEPTH = 1024)
(
  input  logic aclk, aresetn,   // active-low reset

  // Write Address
  input  logic [A_WIDTH-1:0]    awaddr,    // start address of burst
  input  logic [ID_WIDTH-1:0]   awid,
  input  logic [7:0]            awlen,     // beats = awlen + 1, master sends 1 addr per burst
  input  logic [2:0]            awsize,    // bytes per beat = 2^awsize (3 bits: spec allows up to 128 bytes)
  input  logic [1:0]            awburst,   // 00=FIXED, 01=INCR, 10=WRAP
  input  logic                  awvalid,
  output logic                  awready,

  // Write Data
  input  logic [D_WIDTH-1:0]    wdata,
  input  logic [D_WIDTH/8-1:0]  wstrb,     // 1 bit per byte of wdata
  input  logic                  wlast,     // 1 on the last beat of the burst
  input  logic                  wvalid,
  output logic                  wready,

  // Write Response
  output logic [ID_WIDTH-1:0]   bid,       // = awid of the write
  output logic [1:0]            bresp,     // 00=OKAY, 01=EXOKAY, 10=SLVERR, 11=DECERR
  output logic                  bvalid,
  input  logic                  bready,

  // Read Address
  input  logic [A_WIDTH-1:0]    araddr,
  input  logic [ID_WIDTH-1:0]   arid,
  input  logic [7:0]            arlen,
  input  logic [2:0]            arsize,
  input  logic [1:0]            arburst,
  input  logic                  arvalid,
  output logic                  arready,

  // Read Data
  output logic [D_WIDTH-1:0]    rdata,
  output logic [ID_WIDTH-1:0]   rid,       // = arid of the read
  output logic [1:0]            rresp,
  output logic                  rlast,     // 1 on the last read beat
  output logic                  rvalid,
  input  logic                  rready
);

logic [D_WIDTH-1:0] mem [0:DEPTH-1];

// WRITE FSM
// internal signals

typedef enum logic [1:0] {W_IDLE, W_DATA, W_RESP} wr_state_t;
wr_state_t wr_state;

logic [A_WIDTH-1:0]  waddr_q;    // current beat address
logic [7:0]          wlen_q;     // awlen copy
logic [2:0]          wsize_q;    // awsize copy
logic [1:0]          wburst_q;   // awburst copy
logic [ID_WIDTH-1:0] wid_q;      // awid copy
logic [7:0]          wbeat_cnt;  // W beats received

logic [A_WIDTH-1:0]  waddr_next; // address of the next beat
localparam IDX_W = $clog2(DEPTH);

// -----next-address logic-----
logic [A_WIDTH-1:0] incr, wrap_bytes;
always_comb begin
  incr       = 1 << wsize_q;                    // bytes per beat
  wrap_bytes = (wlen_q + 1) << wsize_q;         // total burst bytes
  case (wburst_q)
    2'b00:   waddr_next = waddr_q;                              // FIXED
    2'b01:   waddr_next = waddr_q + incr;                       // INCR
    2'b10:   waddr_next = (waddr_q & ~(wrap_bytes - 1)) |        // WRAP
                          ((waddr_q + incr) & (wrap_bytes - 1));
    default: waddr_next = waddr_q + incr;
  endcase
end

// ---------------- write FSM ----------------
always_ff @(posedge aclk) begin
  if (!aresetn) begin
    wr_state  <= W_IDLE;
    awready   <= 1'b0;
    wready    <= 1'b0;
    bvalid    <= 1'b0;
    bresp     <= 2'b00;
    bid       <= '0;
    waddr_q   <= '0;
    wlen_q    <= '0;
    wsize_q   <= '0;
    wburst_q  <= '0;
    wid_q     <= '0;
    wbeat_cnt <= '0;

  end else begin
    case (wr_state)

      W_IDLE: begin
        awready <= 1'b1;
        if (awvalid && awready) begin          // AW handshake
          waddr_q   <= awaddr;
          wlen_q    <= awlen;
          wsize_q   <= awsize;
          wburst_q  <= awburst;
          wid_q     <= awid;
          wbeat_cnt <= '0;
          awready   <= 1'b0;
          wready    <= 1'b1;
          wr_state  <= W_DATA;
        end
      end

      W_DATA: begin
        if (wvalid && wready) begin            // one beat
          waddr_q   <= waddr_next;
          wbeat_cnt <= wbeat_cnt + 1;
          if (wlast) begin
            wready   <= 1'b0;
            bvalid   <= 1'b1;
            bid      <= wid_q;
            bresp    <= 2'b00;                 // OKAY
            wr_state <= W_RESP;
          end
        end
      end

      W_RESP: begin
        if (bvalid && bready) begin            // B handshake
          bvalid   <= 1'b0;
          wr_state <= W_IDLE;
        end
      end

      default: wr_state <= W_IDLE;
    endcase
  end
end

// ---------------- memory write (byte enables) ----------------
always_ff @(posedge aclk) begin
  if (wr_state == W_DATA && wvalid && wready) begin
    for (int i = 0; i < D_WIDTH/8; i++)
      if (wstrb[i])
        mem[waddr_q[IDX_W+1:2]][8*i +: 8] <= wdata[8*i +: 8]; //memory is a building with 1024 floors (words) and 4 rooms per floor (bytes). The address tells you the floor, i tells you the room, and you put the matching item in that room.
  end
end

// ================= READ SIDE =================
// ---------------- internal signals ----------------
typedef enum logic {R_IDLE, R_DATA} rd_state_t;
rd_state_t rd_state;

logic [A_WIDTH-1:0]  raddr_q;    // current beat address
logic [7:0]          rlen_q;     // arlen copy
logic [2:0]          rsize_q;    // arsize copy
logic [1:0]          rburst_q;   // arburst copy
logic [7:0]          rbeat_cnt;  // R beats sent

logic [A_WIDTH-1:0]  raddr_next;

// ---------------- next-address logic ----------------
logic [A_WIDTH-1:0] rincr, rwrap_bytes;
always_comb begin
  rincr       = 1 << rsize_q;
  rwrap_bytes = (rlen_q + 1) << rsize_q;
  case (rburst_q)
    2'b00:   raddr_next = raddr_q;                                // FIXED
    2'b01:   raddr_next = raddr_q + rincr;                        // INCR
    2'b10:   raddr_next = (raddr_q & ~(rwrap_bytes - 1)) |         // WRAP
                          ((raddr_q + rincr) & (rwrap_bytes - 1));
    default: raddr_next = raddr_q + rincr;
  endcase
end

// ---------------- read FSM ----------------
always_ff @(posedge aclk) begin
  if (!aresetn) begin
    rd_state  <= R_IDLE;
    arready   <= 1'b0;
    rvalid    <= 1'b0;
    rlast     <= 1'b0;
    rdata     <= '0;
    rid       <= '0;
    rresp     <= 2'b00;
    raddr_q   <= '0;
    rlen_q    <= '0;
    rsize_q   <= '0;
    rburst_q  <= '0;
    rbeat_cnt <= '0;
  end else begin
    case (rd_state)
      R_IDLE: begin
        arready <= 1'b1;
        if (arvalid && arready) begin            // AR handshake
          raddr_q   <= araddr;
          rlen_q    <= arlen;
          rsize_q   <= arsize;
          rburst_q  <= arburst;
          rid       <= arid;
          rbeat_cnt <= '0;
          arready   <= 1'b0;
          // put the first beat on the bus
          rdata     <= mem[araddr[IDX_W+1:2]];
          rresp     <= 2'b00;                    // OKAY
          rlast     <= (arlen == 0);             // single-beat burst
          rvalid    <= 1'b1;
          rd_state  <= R_DATA;
        end
      end

      R_DATA: begin
        if (rvalid && rready) begin              // master took this beat
          if (rlast) begin                       // that was the last one
            rvalid   <= 1'b0;
            rlast    <= 1'b0;
            rd_state <= R_IDLE;
          end else begin                         // send the next beat
            raddr_q   <= raddr_next;
            rbeat_cnt <= rbeat_cnt + 1;
            rdata     <= mem[raddr_next[IDX_W+1:2]];
            rlast     <= (rbeat_cnt + 1 == rlen_q);
          end
        end
      end

      default: rd_state <= R_IDLE;
    endcase
  end
end

endmodule
