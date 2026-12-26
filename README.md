# AXI4 Slave Verification with UVM

An AXI4 slave written in SystemVerilog and verified with a UVM testbench. The UVM agent acts as the AXI master, sends constrained-random bursts to the slave, and a scoreboard checks the data that comes back.

## Results

| Item | Result |
|---|---|
| Test result | PASSED |
| Transactions | 200 writes, 200 reads |
| Read bytes checked | 3371 matched, 0 mismatched |
| UVM errors / fatals | 0 / 0 |
| Functional coverage | 94.44% on the main covergroup, 100% on write strobes (61 of 62 bins hit in total) |

![Coverage](axi4_coverage_linkedin.png)

## Testbench architecture

![UVM architecture](axi4_uvm_architecture_v2.png)

1. The sequence randomizes a write, then a read of the same address.
2. The driver turns each item into AXI signals.
3. The slave stores or returns the data.
4. The monitor rebuilds each transaction from the bus.
5. The scoreboard compares read data with its own reference memory.
6. The coverage collector records which cases were exercised.

## Design under test

- 32-bit data and address, 4-bit ID
- 4 KB internal memory
- FIXED, INCR and WRAP bursts
- 1, 2 and 4 byte transfers with write strobes
- Separate write and read state machines

## What is covered

- Operation, ID, address range, burst length, size, burst type, response and write strobes
- Cross: burst type x size
- Cross: operation x burst type x length

## Files

| File | Purpose |
|---|---|
| `axi_slave.sv` | AXI4 slave RTL (the design under test) |
| `axi_if.sv` | AXI interface |
| `axi_pkg.sv` | Package that includes all UVM classes |
| `axi_seq_item.sv` | Transaction and constraints |
| `axi_sequence.sv` | Write then read-back stimulus |
| `axi_driver.sv` | Drives the bus as the master |
| `axi_moniter.sv` | Observes the bus |
| `axi_agent.sv` | Sequencer, driver and monitor |
| `axi_scoreboard.sv` | Reference memory and data checking |
| `axi_coverage.sv` | Functional coverage |
| `axi_env.sv`, `axi_test.sv`, `tb_top.sv` | Environment, test and top module |
| `run.do`, `report.do` | Run the test and build the report |

## How to run

Put all files in one folder, open Questa there, and type:

```
do run.do
```

This compiles the code, runs the test and writes `coverage_report.txt`. Tested with Questa Sim-64 2024.1.

## Known gap and next steps

- The slave always answers OKAY, so the SLVERR coverage bin is not hit. Next: return SLVERR for addresses outside the memory.
- Add random delays on the valid and ready signals.
