# can2b CAN Controller

`can2b` is a synthesizable digital Verilog CAN 2.0B controller with an APB4
programming interface. The current top level implements one CAN channel and
uses separate APB and CAN engine clock domains. This project covers the
controller logic only; the transceiver and electrical CAN layer are out of
scope. The implementation is not a standards certification.

## Overview

The two clock domains are:

- `s_apb_pclk`: APB interface and register file.
- `can_clk`: CAN bit timing, protocol, error management, and CAN-side FIFO
  interfaces.

`can_rx` and `can_tx` are logic-level serial signals. A system may connect
them to a CAN transceiver, but the transceiver, bus wiring, termination, and
electrical behavior are not implemented or verified here.

Implemented functionality includes standard and extended CAN identifiers,
RTR frames, programmable bit timing, TX/RX asynchronous FIFOs, bit
stuffing/de-stuffing, CRC, arbitration, acceptance filtering, error counters,
interrupts, normal mode, and internal loopback. Error-active, error-passive,
and bus-off handling are implemented. Overload frames and sleep/wakeup are
not implemented. The register layout follows the Xilinx DS791-style offsets
used by `sw/can_controller.h`.

## Top-Level Interface

| Port | Width | Description |
| --- | ---: | --- |
| `s_apb_pclk` | 1 | APB clock. |
| `s_apb_presetn` | 1 | Active-low APB reset; deassertion is synchronized internally. |
| `can_clk` | 1 | CAN engine clock. |
| `can_resetn` | 1 | Active-low CAN reset; deassertion is synchronized internally. |
| `s_apb_paddr` | 12 | APB byte address. |
| `s_apb_psel`, `s_apb_penable`, `s_apb_pwrite` | 1 each | APB transfer controls. |
| `s_apb_pwdata` | 32 | APB write data. |
| `s_apb_pstrb` | 4 | APB byte strobes. |
| `s_apb_pprot` | 3 | APB protection attributes; accepted but not interpreted. |
| `s_apb_prdata` | 32 | APB read data. |
| `s_apb_pready` | 1 | Asserted in ACCESS except while an ECR/SR status snapshot is pending. |
| `s_apb_pslverr` | 1 | Invalid or illegal register access indication. |
| `can_rx` | 1 | Asynchronous logic-level serial input; synchronized in the CAN domain. |
| `can_tx` | 1 | Logic-level serial output from the controller. |
| `can_irq` | 1 | APB-domain interrupt request, equal to the reduction of `ISR & IER`. |

## Register Map

All addresses are byte offsets from the controller base address. All accesses
are 32-bit. Invalid accesses and writes to read-only registers produce an APB
error. The CSV below is machine-readable.

```csv
offset,name,access,reset,description
0x000,SRR,RW,0x00000000,"SRST bit 0 is software reset; CEN bit 1 enables CAN"
0x004,MSR,RW,0x00000000,"SLEEP bit 0 and LBACK bit 1; writable only while CEN=0"
0x008,BRPR,RW,0x00000000,"BRP[7:0]; TQ period is (BRP+1) can_clk cycles"
0x00C,BTR,RW,0x000000A5,"TSEG1[3:0], TSEG2[6:4], SJW[8:7], encoded as actual TQ count minus one"
0x010,ECR,RO,0x00000000,"TEC[7:0] and REC[15:8], captured together with ESTAT for ECR/SR reads"
0x014,ESR,RW1C,0x00000000,"ACKER[31], BERR[30], STER[29], FMER[28], CRCER[27]; flags also mirrored in [4:0]"
0x018,SR,RO,status-dependent,"Live controller status; TEC, REC and ESTAT fields come from a coherent snapshot"
0x01C,ISR,RO,0x00000000,"Interrupt status latches; event bits [31:20] are mirrored in [11:0]"
0x020,IER,RW,0x00000000,"Interrupt enable mask"
0x024,ICR,W1C,0x00000000,"Write one to clear corresponding ISR bits"
0x030,TX_ID,WO,0x00000000,"ID[31:21], IDE[19], extended ID[18:1], RTR[0]"
0x034,TX_DLC,WO,0x00000000,"TX DLC in [31:28], or [3:0] when [31:28] is zero; values above 8 cause PSLVERR"
0x038,TX_DW1,WO,0x00000000,"TX data bytes 0-3"
0x03C,TX_DW2,WO,0x00000000,"TX data bytes 4-7; write triggers TX FIFO push"
0x040,TXHPB_ID,WO,0x00000000,"Unused high-priority-buffer staging; no HPB storage or priority path is connected"
0x044,TXHPB_DLC,WO,0x00000000,"Unused high-priority-buffer staging"
0x048,TXHPB_DW1,WO,0x00000000,"Unused high-priority-buffer staging"
0x04C,TXHPB_DW2,WO,0x00000000,"Unused high-priority-buffer staging; HPB full is tied inactive"
0x050,RX_ID,RO,0x00000000,"RX identifier/control at FIFO head"
0x054,RX_DLC,RO,0x00000000,"RX DLC in [31:28]"
0x058,RX_DW1,RO,0x00000000,"RX data bytes 0-3"
0x05C,RX_DW2,RO,0x00000000,"RX data bytes 4-7; read triggers RX FIFO pop"
0x060,AFR,RW,0x00000000,"UAF[3:0] enables filters; all zero accepts every frame"
0x064,AFMR1,RW,0x00000000,"Acceptance filter 1 mask"
0x068,AFIR1,RW,0x00000000,"Acceptance filter 1 identifier"
0x06C,AFMR2,RW,0x00000000,"Acceptance filter 2 mask"
0x070,AFIR2,RW,0x00000000,"Acceptance filter 2 identifier"
0x074,AFMR3,RW,0x00000000,"Acceptance filter 3 mask"
0x078,AFIR3,RW,0x00000000,"Acceptance filter 3 identifier"
0x07C,AFMR4,RW,0x00000000,"Acceptance filter 4 mask"
0x080,AFIR4,RW,0x00000000,"Acceptance filter 4 identifier"
```

Standard IDs use `IDR[31:21]`; extended IDs use `IDR[31:21]` for bits
28:18, `IDR[19]=IDE`, and `IDR[18:1]` for bits 17:0. TX data words are
byte-swapped at the register boundary; use the register-file/testbench
convention when packing payload bytes. Configure timing while `CEN=0`.
TSEG1, TSEG2, and SJW encode actual TQ counts minus one. The BTR reset value
is `0xA5` (TSEG1=5, TSEG2=2, SJW=1).

ECR and SR reads wait for a CAN-domain snapshot of TEC, REC, and ESTAT; the
other SR fields are live APB-domain status values. `SR[31:20]` contains
CONFIG, LBACK, SLEEP, NORMAL, BIDLE, BBSY, ERRWRN, ESTAT, TXHPB-full,
TXFLL, and ACFBSY; `[19:12]` are zero and `[11:0]` mirror the low status
fields. ISR event bits `[31:20]` mirror to `[11:0]`. ESR flags `[31:27]`
mirror to `[4:0]`.

PSTRB handling is register-specific; do not assume every register supports
uniform byte writes. `s_apb_pprot` is accepted but ignored. A write to TX_DW2
requests a FIFO push even when the TX FIFO is full; in that case the FIFO
rejects the entry and reports full status rather than stalling APB.

## RTL Files and Compile Order

The Makefile discovers and sorts `src/**/*.v`; the following explicit order is
also suitable for deterministic compilation:

1. `src/synchronizers/reset_synchronizer.v`
2. `src/synchronizers/two_ff_synchronizer.v`
3. `src/synchronizers/pulse_synchronizer.v`
4. `src/fifo/can_fifo.v`
5. `src/apb_interface/apb_interface.v`
6. `src/can_reg_file/can_reg_file.v`
7. `src/bit_timing_engine/can_baud_gen.v`
8. `src/bit_timing_engine/can_bit_timing_logic.v`
9. `src/bit_timing_engine/can_btl_top.v`
10. `src/tx_path/tx_fifo.v`
11. `src/tx_path/crc_gen.v`
12. `src/tx_path/can_bsp.v`
13. `src/tx_path/can_tx_path_core.v`
14. `src/rx_path/rx_fifo.v`
15. `src/rx_path/bit_destuff.v`
16. `src/rx_path/crc_check.v`
17. `src/rx_path/acceptance_filter.v`
18. `src/rx_path/rx_path_top.v`
19. `src/error_management/error_management_logic.v`
20. `src/can_channel/can_channel_core.v`
21. `src/top/can_top.v`

No RTL define is required. The default Makefile uses Icarus Verilog with
`-g2012 -Wall -Wimplicit -Wportbind -Wselect-range` and adds
`-D VCD_FILE=...` for testbench waveform output. `SIM`, `VVP`, `TOP`, `TB`,
`RTL_SRCS`, `EXTRA_SRCS`, and `BUILD_DIR` are overrideable.

## Parameters

| Module | Parameter | Default | Legal range / constraint | Effect of changing |
| --- | --- | ---: | --- | --- |
| `apb_interface` | `ADDR_WIDTH` | 32 | Positive; top-level use is 12 | APB and decoded address width. |
| `apb_interface` | `DATA_WIDTH` | 32 | Positive, normally multiple of 8 | APB data width; current register wiring is 32-bit. |
| `apb_interface` | `STRB_WIDTH` | `DATA_WIDTH/8` | Positive; normally `DATA_WIDTH/8` | Byte-strobe width. |
| `can_channel_core` | `TX_FIFO_DEPTH` | 4 | Power of two, practical minimum 2 | TX frame capacity and pointer width. |
| `can_channel_core` | `RX_FIFO_DEPTH` | 4 | Power of two, practical minimum 2 | RX frame capacity and pointer width. |
| `can_reg_file` | `ADDR_WIDTH` | 12 | Positive; at least 12 for this map | Register address width. |
| `can_reg_file` | `DATA_WIDTH` | 32 | 32 for current ports | Register data width. |
| `can_fifo` | `DATA_WIDTH` | 128 | Positive; wrappers assume 128 | FIFO payload width. |
| `can_fifo` | `ADDR_WIDTH` | 4 | Integer >= 2; depth is `2**ADDR_WIDTH` | Generic FIFO storage depth and Gray pointer width. |
| `rx_fifo` | `ADDR_WIDTH` | 4 | Integer >= 2 | RX FIFO depth; payload remains 128 bits. |
| `rx_path_top` | `FIFO_ADDR_WIDTH` | 4 | Integer >= 2 | RX FIFO pointer/depth selection. |
| `tx_fifo` | `ADDR_WIDTH` | 4 | Integer >= 2 | TX FIFO depth; payload remains 128 bits. |
| `can_tx_path_core` | `FIFO_ADDR_WIDTH` | 2 | Integer >= 2 | Composed TX FIFO pointer/depth; top passes 2. |
| `two_ff_synchronizer` | `WIDTH` | 1 | Positive integer | Number of synchronized bits. |
| `two_ff_synchronizer` | `INIT_VALUE` | all ones | Exactly `WIDTH` bits | Reset value of both synchronizer stages. |

The top-level fixes both channel FIFO depths at four and passes address width
2 to the TX and RX FIFO paths; generic FIFO defaults do not change this
integration setting. Timing fields are not
parameters: BRP is 0-255, TSEG1 is 0-15 (1-16 TQ), TSEG2 is 0-7 (1-8 TQ), and
SJW is 0-3 (1-4 TQ). SJW is clamped to the configured phase segments.

## Clock and Reset Requirements

The RTL does not specify a guaranteed clock-frequency range or APB-to-CAN
frequency ratio. The domains are intentionally asynchronous; integrations
must meet FIFO throughput, pulse-event capture, CAN timing, and implementation
timing requirements. The checked-in collateral uses 100 MHz APB and
representative 20 MHz CAN values. The XDC expects the actual `can_clk`
constraint to come from the Clocking Wizard.

```text
TQ = (BRP + 1) / f_can_clk
bit time = (1 + (TSEG1 + 1) + (TSEG2 + 1)) * TQ
```

Both clocks must be free-running during operation and APB access. `can_rx` is
asynchronous to `can_clk` and is synchronized inside the bit-timing block.

Reset sequencing:

1. Assert `s_apb_presetn` and `can_resetn` low while both clocks are running.
2. Release reset only with the clocks running; each domain uses asynchronous
   assertion and two-flop synchronous deassertion.
3. Program BRPR, BTR, mode, and filters while `CEN=0` and `SR[31]` reports
   configuration mode.
4. `SRR[0]` generates a software-reset pulse transferred APB-to-CAN through a
   toggle pulse synchronizer.
5. Set `SRR[1]` only after configuration is stable. Timing writes while CEN is
   set are rejected with `pslverr`.
6. In normal mode, transmission is held until 11 consecutive recessive bit
   samples have been observed on the bus; internal loopback bypasses this wait.

## CDC Inventory

| Crossing | Direction | Synchronizing structure |
| --- | --- | --- |
| `s_apb_presetn` | external -> APB | `reset_synchronizer`; async assert, sync deassert |
| `can_resetn` | external -> CAN | `reset_synchronizer`; async assert, sync deassert |
| `SRR[0]` software reset | APB -> CAN | `pulse_synchronizer` toggle plus two destination flops |
| TX FIFO payload/pointers | APB -> CAN | Dual-clock `can_fifo`; Gray write pointer through `two_ff_synchronizer` |
| TX FIFO read pointer | CAN -> APB | Gray pointer through `two_ff_synchronizer` |
| RX FIFO payload/pointers | CAN -> APB | Dual-clock `can_fifo`; Gray pointers through `two_ff_synchronizer` |
| TX success/error/arbitration-lost | CAN -> APB | `pulse_synchronizer` per event |
| RX success/overflow | CAN -> APB | `pulse_synchronizer` per event |
| ACKER/BERR/STER/FMER/CRCER | CAN -> APB | `pulse_synchronizer` per event |
| Busy, bus idle, bus off, error warning, RX full | CAN -> APB | One-bit `two_ff_synchronizer` per status |
| TEC, REC, ESTAT snapshot | CAN -> APB; request/acknowledge returns APB -> CAN | Four-phase bundled-data handshake; ECR/SR reads wait for the captured tuple |
| `can_rx` | external input -> CAN | Two-flop synchronizer in `can_btl_top` |
| Timing/mode configuration | APB -> CAN | Quasi-static direct signals; written only in config mode |

Synchronizer flops carry `ASYNC_REG` attributes. `cons/can_top.xdc` and
`cons/can_top.sgdc` describe first-stage false paths and Gray-pointer CDC
paths. Pulse synchronizers do not queue multiple events; source event rate
must be low enough that destination observations cannot collapse. The
TEC/REC/ESTAT tuple is captured atomically for ECR/SR reads; other status
signals in SR cross independently and are not part of that snapshot.
Keep `can_clk` running during ECR/SR APB reads; otherwise the snapshot
handshake cannot complete and PREADY remains low.

## Build and Simulation

```sh
make
make compile
make run
make TOP=tb_can_regfile TB=sim/can_reg_file/tb_can_regfile.v
make TOP=tb_busoff_idle_recovery TB=sim/top/tb_busoff_idle_recovery.v
make wave
make clean
```

Testbenches are under `sim/`; generated VVP/VCD files are under `build/`.

## Known Limitations and Deliberately Unimplemented Features

- Only one channel is instantiated in `can_top`; dual-channel support is an
  expansion point, not a current feature.
- The TX HPB registers and push pulse exist, but no independent HPB storage or
  priority path is connected; `tx_hpb_full` is tied low.
- Sleep entry, wakeup detection, and their interrupts are tied inactive in the
  current integration.
- CAN overload-frame detection and generation are not implemented.
- `acfb_busy` is tied inactive; acceptance filtering is combinational.
- APB inserts wait states only for ECR/SR status snapshots. TX writes are not
  backpressured when the TX FIFO is full; the write is rejected by the FIFO
  and full status is reported.
- TEC, REC, and ESTAT are captured together for ECR/SR reads. Other status
  fields in SR are sampled through their own synchronizers and are not
  guaranteed to represent the exact same CAN-clock cycle.
- FIFO memory is a register array; target-specific RAM inference/collision
  behavior is not guaranteed.
- CAN-FD, bit-rate switching, payloads above eight bytes, timestamps, DMA,
  and bus monitoring are intentionally not implemented.
- TX rejects DLC values above 8. RX preserves a received DLC above 8 but caps
  payload capture at eight bytes; RX does not enforce the SRR/reserved-bit
  values.
- Bus-off begins at internal TEC 256 while the exposed 8-bit TEC saturates at
  255. Recovery requires 128 occurrences of 11 consecutive recessive bits;
  recovery behavior should still be verified in the target integration.
- The digital `can_rx`/`can_tx` interface does not implement or verify a CAN
  transceiver, differential signaling, bus termination, or electrical limits.
- Timing collateral contains representative clock assumptions; integrators
  must provide actual board and Clocking Wizard constraints.

## Suggested Verification Focus Areas

1. **Bit timing:** sweep BRP/TSEG1/TSEG2/SJW extremes, sample-point placement,
   hard synchronization, late TSEG1 edges, early TSEG2 edges, and long
   dominant runs. Check that one edge cannot cause repeated resynchronization.
2. **Arbitration and errors:** collide transmitters, verify dominant-over-
   recessive arbitration and retransmission, then inject ACK, bit, stuff, form,
   and CRC errors. Check TEC/REC, error-passive, and the internal 256 bus-off
   threshold.
3. **Frame boundaries:** exhaustively exercise standard/extended IDs, RTR,
   DLC 0/8, all payload patterns, stuffing boundaries, CRC, EOF, and malformed
   frames.
4. **FIFO CDC:** vary unrelated clock frequency and phase, fill/drain at the
   same time, reset one side, test full/empty edges, and prove no duplicate or
   lost frame at pointer wrap.
5. **APB semantics:** test setup/access phases, ECR/SR snapshot wait states,
   register-specific byte-strobe behavior, invalid offsets, read-only writes,
   timing writes while enabled, W1C races, TX push ordering, and RX pop exactly
   on `RX_DW2` reads.
6. **Event delivery:** generate back-to-back TX/RX/error events and verify
   pulse delivery, ISR latching, masking, clearing, and no spurious repeats.
7. **Reset:** assert/release either reset independently, vary clock start order,
   reset during traffic, and check no stale FIFO pointer, toggle, status, or
   CAN output survives.
8. **Loopback and CDC sign-off:** verify loopback keeps `can_tx` recessive,
   normal mode uses the `can_rx` input, and XDC/SGDC synchronizer selectors
   still match after hierarchy changes.

## Repository Layout

| Directory | Contents |
| --- | --- |
| `src/` | Synthesizable RTL. |
| `sim/` | Unit, subsystem, and integration testbenches. |
| `cons/` | Vivado XDC, SpyGlass SGDC, and CDC wrappers. |
| `sw/` | C register definitions and access helpers. |
| `build/` | Generated simulation outputs and waveforms. |
| `Makefile` | Icarus/VVP build and simulation entry points. |