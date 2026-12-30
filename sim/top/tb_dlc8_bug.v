`timescale 1ns / 1ps
// ============================================================
// tb_dlc8_bug.v -- Targeted testbench for the DLC=8 bug fix.
//
// Root cause (pre-fix):
//   total_data_bits = {eff_dlc, 3'b000}  -- was 7-bit wire
//   [5:0] slice truncated bit[6]
//   For DLC=8: 64 = 7'b1_000000 -> [5:0]=0 -> always-true exit condition
//   ST_DATA / RX_DATA exited after just 1 bit instead of 64.
//
// Fix: widen to 8-bit and use [6:0] in comparisons.
//
// Byte-order note:
//   APB writes byte-swap DW1/DW2 (big-endian on wire, little-endian APB).
//   Internal rx_dw1r_host = bswap(APB write value).
//   Each test resets both nodes after readback to isolate controller state.
// ============================================================
module tb_dlc8_bug;

  reg clk_100mhz, can_clk, reset_rtl;
  initial begin clk_100mhz=0; forever #5  clk_100mhz=~clk_100mhz; end
  initial begin can_clk=0;    forever #25 can_clk=~can_clk;        end

  wire can_tx_0, can_tx_1;
  wire can_bus_level = (can_tx_0===1'b0||can_tx_1===1'b0) ? 1'b0 : 1'b1;

  reg [11:0] paddr0; reg psel0,penable0,pwrite0; reg [31:0] pwdata0;
  reg [3:0] pstrb0=4'hF; reg [2:0] pprot0=3'b000;
  wire [31:0] prdata0; wire pready0,pslverr0,irq0;

  reg [11:0] paddr1; reg psel1,penable1,pwrite1; reg [31:0] pwdata1;
  reg [3:0] pstrb1=4'hF; reg [2:0] pprot1=3'b000;
  wire [31:0] prdata1; wire pready1,pslverr1,irq1;

  localparam ADDR_SRR=12'h000, ADDR_MSR=12'h004, ADDR_BRPR=12'h008;
  localparam ADDR_BTR=12'h00C, ADDR_IER=12'h020, ADDR_ICR=12'h024;
  localparam ADDR_TX_ID=12'h030, ADDR_TX_DLC=12'h034;
  localparam ADDR_TX_DW1=12'h038, ADDR_TX_DW2=12'h03C;
  localparam ADDR_RX_ID=12'h050, ADDR_RX_DLC=12'h054;
  localparam ADDR_RX_DW1=12'h058, ADDR_RX_DW2=12'h05C;

  can_top can_node0(.s_apb_pclk(clk_100mhz),.s_apb_presetn(reset_rtl),
    .can_clk(can_clk),.can_resetn(reset_rtl),
    .can_rx(can_bus_level),.can_tx(can_tx_0),.can_irq(irq0),
    .s_apb_paddr(paddr0),.s_apb_psel(psel0),.s_apb_penable(penable0),
    .s_apb_pwrite(pwrite0),.s_apb_pwdata(pwdata0),.s_apb_pstrb(pstrb0),
    .s_apb_pprot(pprot0),.s_apb_prdata(prdata0),.s_apb_pready(pready0),
    .s_apb_pslverr(pslverr0));

  can_top can_node1(.s_apb_pclk(clk_100mhz),.s_apb_presetn(reset_rtl),
    .can_clk(can_clk),.can_resetn(reset_rtl),
    .can_rx(can_bus_level),.can_tx(can_tx_1),.can_irq(irq1),
    .s_apb_paddr(paddr1),.s_apb_psel(psel1),.s_apb_penable(penable1),
    .s_apb_pwrite(pwrite1),.s_apb_pwdata(pwdata1),.s_apb_pstrb(pstrb1),
    .s_apb_pprot(pprot1),.s_apb_prdata(prdata1),.s_apb_pready(pready1),
    .s_apb_pslverr(pslverr1));

  // Monitor RX on node1
  always @(posedge can_clk) begin
    if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_valid)
      $display("[%0t ns] [MON] RX: ID=%08h DLC=%08h DW1=%08h DW2=%08h",$time,
        can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_idr,
        can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dlcr,
        can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dw1r,
        can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dw2r);
  end

  // Count actual data bits in ST_DATA (node0)
  reg [6:0] data_bit_cnt; reg prev_dst;
  wire in_dst = (can_node0.u_can_ch0.u_tx_path_core.u_bsp.state==5'd9);
  always @(posedge can_clk) begin
    prev_dst<=in_dst;
    if (in_dst&&!prev_dst) data_bit_cnt<=0;
    else if (in_dst&&can_node0.u_can_ch0.u_tx_path_core.u_bsp.bit_tick&&
             !can_node0.u_can_ch0.u_tx_path_core.u_bsp.insert_stuff)
      data_bit_cnt<=data_bit_cnt+1;
  end

  task apb_write_0; input [11:0] a; input [31:0] d; begin
    @(negedge clk_100mhz); paddr0=a;pwdata0=d;pwrite0=1;psel0=1;penable0=0;
    @(negedge clk_100mhz); penable0=1;
    @(negedge clk_100mhz);
    if(pready0!==1'b1||pslverr0===1'b1) $fatal(1,"APB0 wr fail @%h",a);
    psel0=0;penable0=0;pwrite0=0;
  end endtask

  task apb_write_1; input [11:0] a; input [31:0] d; begin
    @(negedge clk_100mhz); paddr1=a;pwdata1=d;pwrite1=1;psel1=1;penable1=0;
    @(negedge clk_100mhz); penable1=1;
    @(negedge clk_100mhz);
    if(pready1!==1'b1||pslverr1===1'b1) $fatal(1,"APB1 wr fail @%h",a);
    psel1=0;penable1=0;pwrite1=0;
  end endtask

  task apb_read_1; input [11:0] a; output [31:0] d; begin
    @(negedge clk_100mhz); paddr1=a;pwrite1=0;psel1=1;penable1=0;
    @(negedge clk_100mhz); penable1=1;
    @(negedge clk_100mhz);
    d=prdata1;
    psel1=0;penable1=0;pwrite1=0;
  end endtask

  task initialize_can_nodes;
    begin
      data_bit_cnt = 7'd0;
      prev_dst = 1'b0;
      reset_rtl = 1'b0;
      #5000;
      reset_rtl = 1'b1;

      apb_write_0(ADDR_MSR, 32'h0);
      apb_write_1(ADDR_MSR, 32'h0);
      apb_write_0(ADDR_BRPR, 32'h0);
      apb_write_1(ADDR_BRPR, 32'h0);
      apb_write_0(ADDR_BTR, 32'h00000155);
      apb_write_1(ADDR_BTR, 32'h00000155);
      apb_write_1(ADDR_IER, 32'h00000010);
      apb_write_0(ADDR_SRR, 32'h00000002);
      apb_write_1(ADDR_SRR, 32'h00000002);
      #5000;
    end
  endtask

  integer pass_cnt, fail_cnt;

  task run_test;
    input [31:0] tx_id, tx_dlc, tx_dw1, tx_dw2;
    input [31:0] exp_id, exp_dlc, exp_dw1, exp_dw2;
    input [8*32-1:0] label;
    reg timed_out;
    reg [31:0] g_id,g_dlc,g_dw1,g_dw2;
    reg [6:0] bits;
    integer ebits;
    begin
      timed_out=0; ebits=tx_dlc[31:28]*8;
      initialize_can_nodes();
      $display("\n--- TEST: %0s ---",label);
      $display("    TX: ID=%08h DLC=%08h DW1=%08h DW2=%08h (expect %0d data bits)",
               tx_id,tx_dlc,tx_dw1,tx_dw2,ebits);

      apb_write_1(ADDR_ICR,32'hFFFFFFFF);
      apb_write_0(ADDR_TX_ID, tx_id);
      apb_write_0(ADDR_TX_DLC,tx_dlc);
      apb_write_0(ADDR_TX_DW1,tx_dw1);
      apb_write_0(ADDR_TX_DW2,tx_dw2);

      fork : wt
        begin wait(irq1===1'b1); end
        begin #250000; timed_out=1; end
      join_any
      disable wt;

      @(posedge clk_100mhz); @(posedge clk_100mhz);
      bits = data_bit_cnt;

      // Read RX registers via APB (triggers FIFO pop on RX_DW2 read)
      apb_read_1(ADDR_RX_ID,  g_id);
      apb_read_1(ADDR_RX_DLC, g_dlc);
      apb_read_1(ADDR_RX_DW1, g_dw1);
      apb_read_1(ADDR_RX_DW2, g_dw2); // pops FIFO

      apb_write_1(ADDR_ICR,32'hFFFFFFFF);
      #5000;

      if(timed_out) begin
        $display("[FAIL] %0s -- TIMEOUT. data bits=%0d want=%0d",label,bits,ebits);
        fail_cnt=fail_cnt+1;
      end else if(g_id===exp_id&&g_dlc===exp_dlc&&g_dw1===exp_dw1&&g_dw2===exp_dw2&&
                  bits==ebits) begin
        $display("[PASS] %0s  (data bits=%0d, wanted %0d)",label,bits,ebits);
        pass_cnt=pass_cnt+1;
      end else begin
        $display("[FAIL] %0s -- MISMATCH. data bits=%0d want=%0d",label,bits,ebits);
        $display("    Exp: ID=%08h DLC=%08h DW1=%08h DW2=%08h",exp_id,exp_dlc,exp_dw1,exp_dw2);
        $display("    Got: ID=%08h DLC=%08h DW1=%08h DW2=%08h",g_id,g_dlc,g_dw1,g_dw2);
        fail_cnt=fail_cnt+1;
      end
    end
  endtask

  initial begin
    pass_cnt=0; fail_cnt=0;
    psel0=0;penable0=0;pwrite0=0;
    psel1=0;penable1=0;pwrite1=0;

    reset_rtl=0;

    // Test 1: STD DLC=8
    // APB DW1=0xDEADBEEF -> internal bswap -> 0xEFBEADDE
    // APB reads DW1: applies another bswap -> 0xDEADBEEF (round-trips correctly)
    run_test(32'h24600000, 32'h80000000,
             32'hDEADBEEF, 32'h12345678,
             32'h24600000, 32'h80000000,
             32'hDEADBEEF, 32'h12345678,
             "STD DLC=8");

    // Test 2: EXT DLC=8
    run_test(32'hFFFFFFFE, 32'h80000000,
             32'hCAFEBABE, 32'hA5A55A5A,
             32'hFFFFFFFE, 32'h80000000,
             32'hCAFEBABE, 32'hA5A55A5A,
             "EXT DLC=8");

    // Test 3: STD DLC=7 sanity
    // 7 bytes = DW1[31:0] + DW2[31:8]; DW2[7:0] is not sent
    // After write bswap and read bswap, DW1 round-trips
    // DW2 sent 3 bytes (after bswap: 0x00000055 -> bytes [b0=0x55,b1=0,b2=0,b3=0]
    //   on the bus: b3,b2,b1 (most significant 3 of 4 bytes), b0 not sent for DLC=7
    // Actually DW2 for DLC=7: bytes 4,5,6 of the 7-byte payload
    //   frame_data = {tx_data0, tx_data1}
    //   After write, tx_data0=bswap(0x11223344)=0x44332211
    //                tx_data1=bswap(0x55000000)=0x00000055
    //   frame_data[63:0] = {0x44332211, 0x00000055}
    //   Bits sent MSB first: frame_data[63], [62] ... 
    //   Byte 0 = frame_data[63:56] = 0x44, Byte 1 = 0x33 ... Byte 3 = 0x11
    //   Byte 4 = frame_data[31:24] = 0x00, Byte 5 = 0x00, Byte 6 = 0x00
    //   So DW1 on bus: 0x44332211, DW2 on bus: bytes 4-6 = 0x000000xx (only 3 bytes stored)
    //   RX stores: rx_data_reg[63:32]=0x44332211 (full DW1), rx_data_reg[31:8]=3 bytes of DW2
    //   rx_frame_dw1r = 0x44332211, rx_frame_dw2r = 0x00000000 (last byte not received)
    //   APB reads apply bswap: DW1 read = bswap(0x44332211) = 0x11223344 ✓
    //                           DW2 read = bswap(0x00000000) = 0x00000000
    run_test(32'h24600000, 32'h70000000,
             32'h11223344, 32'h55000000,
             32'h24600000, 32'h70000000,
             32'h11223344, 32'h00000000,  // DW2 byte[4-6]=0,0,0 (from bswapped DW2=0x00000055)
             "STD DLC=7 sanity");

    // Test 4: STD DLC=1 sanity
    // 1 byte = only byte 0 = frame_data[63:56]
    //   tx_data0 = bswap(0xAA000000) = 0x000000AA
    //   frame_data[63:56] = 0x00 -> Byte 0 = 0x00 !
    // Wait -- writing 0xAA000000 -> bswap -> 0x000000AA
    // frame_data = {0x000000AA, 0x00000000}
    // frame_data[63:56] = 0x00 (MSB byte of 0x000000AA = 0x00)
    // So byte[0] on bus = 0x00, NOT 0xAA!
    // To send 0xAA as byte[0]: write APB DW1 = 0xAA000000? No.
    // frame_data[63:56] = tx_data0[31:24] = bswap(APB_DW1)[31:24]
    // bswap(APB_DW1)[31:24] = APB_DW1[7:0]
    // So APB_DW1[7:0] = 0xAA => APB_DW1 = 0x000000AA
    // Then bswap(0x000000AA) = 0xAA000000
    // frame_data[63:56] = 0xAA ✓
    // rx_data_reg[63:56] = 0xAA, rx_frame_dw1r[31:24]=0xAA -> rest 0
    // APB read DW1 = bswap(0xAA000000) = 0x000000AA ✓
    run_test(32'h24600000, 32'h10000000,
             32'h000000AA, 32'h00000000,
             32'h24600000, 32'h10000000,
             32'h000000AA, 32'h00000000,
             "STD DLC=1 sanity");

    // Exercise every DLC with one fixed eight-byte payload:
    // 11 22 33 44 88 77 66 55.
    run_test(32'h24600000, 32'h00000000,
             32'h44332211, 32'h55667788,
             32'h24600000, 32'h00000000,
             32'h00000000, 32'h00000000,
             "DLC=0 empty payload");
    run_test(32'h24600000, 32'h10000000,
             32'h44332211, 32'h55667788,
             32'h24600000, 32'h10000000,
             32'h00000011, 32'h00000000,
             "DLC=1 fixed payload");
    run_test(32'h24600000, 32'h20000000,
             32'h44332211, 32'h55667788,
             32'h24600000, 32'h20000000,
             32'h00002211, 32'h00000000,
             "DLC=2 fixed payload");
    run_test(32'h24600000, 32'h30000000,
             32'h44332211, 32'h55667788,
             32'h24600000, 32'h30000000,
             32'h00332211, 32'h00000000,
             "DLC=3 fixed payload");
    run_test(32'h24600000, 32'h40000000,
             32'h44332211, 32'h55667788,
             32'h24600000, 32'h40000000,
             32'h44332211, 32'h00000000,
             "DLC=4 fixed payload");
    run_test(32'h24600000, 32'h50000000,
             32'h44332211, 32'h55667788,
             32'h24600000, 32'h50000000,
             32'h44332211, 32'h00000088,
             "DLC=5 fixed payload");
    run_test(32'h24600000, 32'h60000000,
             32'h44332211, 32'h55667788,
             32'h24600000, 32'h60000000,
             32'h44332211, 32'h00007788,
             "DLC=6 fixed payload");
    run_test(32'h24600000, 32'h70000000,
             32'h44332211, 32'h55667788,
             32'h24600000, 32'h70000000,
             32'h44332211, 32'h00667788,
             "DLC=7 fixed payload");
    run_test(32'h24600000, 32'h80000000,
             32'h44332211, 32'h55667788,
             32'h24600000, 32'h80000000,
             32'h44332211, 32'h55667788,
             "DLC=8 fixed payload");

    $display("\n===========================================");
    $display("  tb_dlc8_bug: PASS=%0d  FAIL=%0d / 13",pass_cnt,fail_cnt);
    if (fail_cnt==0) begin
      $display("  ALL DLC AND PAYLOAD TESTS PASSED!");
    end else begin
      $fatal(1, "  FAILURES REMAIN!");
    end
    $display("===========================================\n");
    $finish;
  end
endmodule
