interface axi_if #(parameter A_WIDTH = 32, D_WIDTH = 32, ID_WIDTH = 4)
                  (input logic aclk, input logic aresetn);
// Address Write
logic [A_WIDTH-1:0] awaddr;
logic [ID_WIDTH-1:0] awid;
logic [7:0] awlen; //It tells us how many beats are transferred
logic [2:0] awsize;  //It tells us how many bytes are transferred in each beat.
logic [1:0] awburst;   // type of brust
logic awvalid, awready;

// Write data
logic [D_WIDTH-1:0] wdata;
logic [D_WIDTH/8-1:0] wstrb; //It has 1 bit per byte of wdata and says which bytes are real and should be written
logic wlast, wvalid, wready;  //wlast is a 1-bit signal the master sets to 1 on the last data beat of a burst

// Write Response
logic [ID_WIDTH-1:0] bid;
logic [1:0] bresp; // ok=00, exokay=01(exclusive access), slverr=10(slave error), decerr=11(addr decode error)  
logic bvalid, bready;

//Read Addr 
logic [A_WIDTH-1:0] araddr;
logic [ID_WIDTH-1:0] arid;
logic [7:0] arlen;
logic [2:0] arsize;
logic [1:0] arburst;
logic arvalid, arready;

// Read Data
logic [D_WIDTH-1:0] rdata;
logic [ID_WIDTH-1:0] rid;
logic [1:0] rresp;
logic rlast, rvalid, rready;

endinterface