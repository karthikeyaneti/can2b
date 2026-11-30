`timescale 1ns / 1ps

// Debug testbench - adds $display probes to trace BSP/BTL state
module tb_dual_can_verify;

  reg clk_100mhz;
  reg can_clk;
  reg reset_rtl;

  initial begin clk_100mhz = 1'b0; forever #5  clk_100mhz = ~clk_100mhz; end
  // Keep the protocol timing ratios, but run the CAN clock faster so a failed
  // frame cannot make the simulation appear hung for minutes.
  initial begin can_clk    = 1'b0; forever #25 can_clk    = ~can_clk;    end

  wire can_tx_0, can_tx_1;
  wire can_bus_level = (can_tx_0 === 1'b0 || can_tx_1 === 1'b0) ? 1'b0 : 1'b1;

  reg  [11:0] paddr0;
  reg         psel0, penable0, pwrite0;
  reg  [31:0] pwdata0;
  reg  [3:0]  pstrb0 = 4'hF;
  reg  [2:0]  pprot0 = 3'b000;
  wire [31:0] prdata0;
  wire        pready0, pslverr0, irq0;

  reg  [11:0] paddr1;
  reg         psel1, penable1, pwrite1;
  reg  [31:0] pwdata1;
  reg  [3:0]  pstrb1 = 4'hF;
  reg  [2:0]  pprot1 = 3'b000;
  wire [31:0] prdata1;
  wire        pready1, pslverr1, irq1;

  localparam ADDR_SRR    = 12'h000;
  localparam ADDR_MSR    = 12'h004;
  localparam ADDR_BRPR   = 12'h008;
  localparam ADDR_BTR    = 12'h00C;
  localparam ADDR_IER    = 12'h020;
  localparam ADDR_ICR    = 12'h024;
  localparam ADDR_TX_ID  = 12'h030;
  localparam ADDR_TX_DLC = 12'h034;
  localparam ADDR_TX_DW1 = 12'h038;
  localparam ADDR_TX_DW2 = 12'h03C;
  localparam ADDR_RX_ID  = 12'h050;
  localparam ADDR_RX_DLC = 12'h054;
  localparam ADDR_RX_DW1 = 12'h058;
  localparam ADDR_RX_DW2 = 12'h05C;

  can_top can_node0 (
    .s_apb_pclk    (clk_100mhz), .s_apb_presetn (reset_rtl),
    .can_clk       (can_clk),    .can_resetn    (reset_rtl),
    .can_rx        (can_bus_level), .can_tx     (can_tx_0),
    .can_irq       (irq0),
    .s_apb_paddr   (paddr0),  .s_apb_psel    (psel0),
    .s_apb_penable (penable0),.s_apb_pwrite  (pwrite0),
    .s_apb_pwdata  (pwdata0), .s_apb_pstrb   (pstrb0),
    .s_apb_pprot   (pprot0),  .s_apb_prdata  (prdata0),
    .s_apb_pready  (pready0), .s_apb_pslverr (pslverr0)
  );

  can_top can_node1 (
    .s_apb_pclk    (clk_100mhz), .s_apb_presetn (reset_rtl),
    .can_clk       (can_clk),    .can_resetn    (reset_rtl),
    .can_rx        (can_bus_level), .can_tx     (can_tx_1),
    .can_irq       (irq1),
    .s_apb_paddr   (paddr1),  .s_apb_psel    (psel1),
    .s_apb_penable (penable1),.s_apb_pwrite  (pwrite1),
    .s_apb_pwdata  (pwdata1), .s_apb_pstrb   (pstrb1),
    .s_apb_pprot   (pprot1),  .s_apb_prdata  (prdata1),
    .s_apb_pready  (pready1), .s_apb_pslverr (pslverr1)
  );

  always @(posedge can_clk) begin
    if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_valid)
      $display("[%0t ns] Node 1 received ID=%08h DLC=%08h DW1=%08h DW2=%08h",
               $time, can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_idr,
               can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dlcr,
               can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dw1r,
               can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dw2r);
  end


  // APB Write Tasks
  task apb_write_0(input [11:0] addr, input [31:0] data);
    begin
      @(negedge clk_100mhz);
      paddr0 = addr; pwdata0 = data; pwrite0 = 1; psel0 = 1; penable0 = 0;
      @(negedge clk_100mhz); penable0 = 1;
      @(negedge clk_100mhz);
      if (pready0 !== 1'b1 || pslverr0 === 1'b1)
        $fatal(1, "APB write 0 failed at 0x%03h (pready=%b, pslverr=%b)", addr, pready0, pslverr0);
      psel0 = 0; penable0 = 0; pwrite0 = 0;
    end
  endtask

  task apb_write_1(input [11:0] addr, input [31:0] data);
    begin
      @(negedge clk_100mhz);
      paddr1 = addr; pwdata1 = data; pwrite1 = 1; psel1 = 1; penable1 = 0;
      @(negedge clk_100mhz); penable1 = 1;
      @(negedge clk_100mhz);
      if (pready1 !== 1'b1 || pslverr1 === 1'b1)
        $fatal(1, "APB write 1 failed at 0x%03h (pready=%b, pslverr=%b)", addr, pready1, pslverr1);
      psel1 = 0; penable1 = 0; pwrite1 = 0;
    end
  endtask
  initial begin
    psel0 = 0; penable0 = 0; pwrite0 = 0;
    psel1 = 0; penable1 = 0; pwrite1 = 0;
    
    reset_rtl = 1'b0; 
    #5000;            
    reset_rtl = 1'b1; 
    $display("[%0t ns] Reset released. Configuring cores...", $time);

    apb_write_0(ADDR_MSR,  32'h00000000); 
    apb_write_1(ADDR_MSR,  32'h00000000); 

    apb_write_0(ADDR_BRPR, 32'h00000000); 
    apb_write_1(ADDR_BRPR, 32'h00000000); 
    apb_write_0(ADDR_BTR,  32'h00000155); 
    apb_write_1(ADDR_BTR,  32'h00000155); 

    // VITAL FIX: Correct IER bit (Bit 4) based on tb_two_can_cores.v
    apb_write_1(ADDR_IER,  32'h00000010); 

    apb_write_0(ADDR_SRR,  32'h00000002); 
    apb_write_1(ADDR_SRR,  32'h00000002); 

    $display("[%0t ns] Waiting 5us for CAN cores to observe Bus Idle...", $time);
    #5000;

    // Transmit Frame matching tb_two_can_cores.v exactly
    $display("[%0t ns] Transmitting frame from Node 0...", $time);
    apb_write_0(ADDR_TX_ID,  32'h24600000); // ID: 0x123
    apb_write_0(ADDR_TX_DLC, 32'h10000000); // DLC: 1 byte
    apb_write_0(ADDR_TX_DW1, 32'h00000055); // Payload: 0x55, APB byte order
    apb_write_0(ADDR_TX_DW2, 32'h00000000); // Trigger

    // IRQ Watchdog: IRQ is a latched level until ICR clears the RX event.
    fork: receive_wait
      begin
        wait (irq1 === 1'b1);
      end
      begin
        #100000;
        $fatal(1, "[%0t ns] Timeout waiting for Node 1 RX interrupt", $time);
      end
    join_any
    disable receive_wait;
    $display("[%0t ns] Node 1 RX interrupt asserted", $time);
    // Stop the transmitting node after the acknowledged frame so its TX FIFO
    // cannot start a second frame before APB readback.
    force can_node0.u_can_ch0.u_reg_file.cen_reg = 1'b0;
    force can_node1.u_can_ch0.u_reg_file.cen_reg = 1'b0;
    
    // Verify the host-side RX register values. These are the same signals used
    // by the APB register file for RX_ID/RX_DLC/RX_DW1/RX_DW2 readback.
    #100;
    if (can_node1.u_can_ch0.rx_idr_host === 32'h24600000) $display("  -> ID Verified");
    else $fatal(1, "  -> ID ERROR: got 0x%08h", can_node1.u_can_ch0.rx_idr_host);

    if (can_node1.u_can_ch0.rx_dlcr_host === 32'h10000000) $display("  -> DLC Verified");
    else $fatal(1, "  -> DLC ERROR: got 0x%08h", can_node1.u_can_ch0.rx_dlcr_host);

    if (can_node1.u_can_ch0.rx_dw1r_host === 32'h55000000) $display("  -> DW1 Verified");
    else $fatal(1, "  -> DW1 ERROR: got 0x%08h", can_node1.u_can_ch0.rx_dw1r_host);

    if (can_node1.u_can_ch0.rx_dw2r_host === 32'h00000000) $display("  -> DW2 Verified");
    else $fatal(1, "  -> DW2 ERROR: got 0x%08h", can_node1.u_can_ch0.rx_dw2r_host);

    //-------------------------------------------------------------
    // Phase 2: Simultaneous TX Arbitration Loss & RX Continuation
    //-------------------------------------------------------------
    release can_node0.u_can_ch0.u_reg_file.cen_reg;
    release can_node1.u_can_ch0.u_reg_file.cen_reg;
    // Hardware reset both cores so TX/RX FIFOs are clean for Phase 2
    reset_rtl = 1'b0;
    #500;
    reset_rtl = 1'b1;
    #200;
    apb_write_0(ADDR_MSR,  32'h00000000);
    apb_write_1(ADDR_MSR,  32'h00000000);
    apb_write_0(ADDR_BRPR, 32'h00000000);
    apb_write_1(ADDR_BRPR, 32'h00000000);
    apb_write_0(ADDR_BTR,  32'h00000155);
    apb_write_1(ADDR_BTR,  32'h00000155);
    apb_write_0(ADDR_SRR,  32'h00000002);
    apb_write_1(ADDR_SRR,  32'h00000002);
    #5000;

    $display("[%0t ns] Phase 2: Simultaneous TX (Node 0 ID=0x100 vs Node 1 ID=0x101)...", $time);
    fork
      begin
        apb_write_0(ADDR_TX_ID,  32'h20000000); // ID: 0x100 (higher priority)
        apb_write_0(ADDR_TX_DLC, 32'h10000000); // DLC: 1 byte
        apb_write_0(ADDR_TX_DW1, 32'h000000AA); // Payload: 0xAA
        apb_write_0(ADDR_TX_DW2, 32'h00000000); // Trigger
      end
      begin
        apb_write_1(ADDR_TX_ID,  32'h20200000); // ID: 0x101 (loses arbitration)
        apb_write_1(ADDR_TX_DLC, 32'h10000000); // DLC: 1 byte
        apb_write_1(ADDR_TX_DW1, 32'h000000BB); // Payload: 0xBB
        apb_write_1(ADDR_TX_DW2, 32'h00000000); // Trigger
      end
    join

    begin : phase2_check
      reg n1_arblst;
      reg n1_rx_winner;
      reg n0_tx_done;
      integer cyc;
      n1_arblst    = 1'b0;
      n1_rx_winner = 1'b0;
      n0_tx_done   = 1'b0;

      for (cyc = 0; cyc < 1000000; cyc = cyc + 1) begin
        @(posedge can_clk);
        if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.tx_arblst_pulse) begin
          n1_arblst = 1'b1;
          if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_state == 5'd0)
            $fatal(1, "[%0t ns] Node 1 rx_state reset to RX_IDLE on arbitration loss!", $time);
        end
        if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_ok_pulse && !n1_rx_winner) begin
          if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_idr  === 32'h20000000 &&
              can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dw1r === 32'hAA000000) begin
            n1_rx_winner = 1'b1;
          end else begin
            $fatal(1, "[%0t ns] Node 1 received wrong winning frame: IDR=%08h DW1=%08h",
                   $time, can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_idr,
                   can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dw1r);
          end
        end
        if (can_node0.u_can_ch0.u_tx_path_core.u_bsp.tx_success_pulse) begin
          n0_tx_done = 1'b1;
        end
        if (n1_arblst && n1_rx_winner && n0_tx_done)
          cyc = 1000000;
      end

      if (!n1_arblst || !n1_rx_winner || !n0_tx_done) begin
        $fatal(1, "[%0t ns] Phase 2 FAILED: arblst=%b n1_rx=%b n0_tx=%b",
               $time, n1_arblst, n1_rx_winner, n0_tx_done);
      end
      $display("  -> Arbitration Loss & Winning-Frame RX Verified!");
    end

    //-------------------------------------------------------------
    // Phase 3: Corrupt a received EOF bit and verify receiver error flag
    //-------------------------------------------------------------
    reset_rtl = 1'b0;
    #500;
    reset_rtl = 1'b1;
    #200;
    apb_write_0(ADDR_MSR,  32'h00000000);
    apb_write_1(ADDR_MSR,  32'h00000000);
    apb_write_0(ADDR_BRPR, 32'h00000000);
    apb_write_1(ADDR_BRPR, 32'h00000000);
    apb_write_0(ADDR_BTR,  32'h00000155);
    apb_write_1(ADDR_BTR,  32'h00000155);
    apb_write_0(ADDR_SRR,  32'h00000002);
    apb_write_1(ADDR_SRR,  32'h00000002);
    #5000;

    $display("[%0t ns] Phase 3: Corrupting a received frame's EOF...", $time);
    apb_write_0(ADDR_TX_ID,  32'h24600000);
    apb_write_0(ADDR_TX_DLC, 32'h10000000);
    apb_write_0(ADDR_TX_DW1, 32'h0000005A);
    apb_write_0(ADDR_TX_DW2, 32'h00000000);

    fork : eof_alignment_wait
      begin
        wait (can_node0.u_can_ch0.u_tx_path_core.u_bsp.state == 5'd14 &&
              can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_state == 5'd14);
      end
      begin
        #100000;
        $fatal(1, "[%0t ns] Timeout aligning malformed EOF injection", $time);
      end
    join_any
    disable eof_alignment_wait;

    @(negedge can_clk);
    force can_bus_level = 1'b0;
    fork : malformed_error_wait
      begin
        wait (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_error_pulse === 1'b1);
      end
      begin
        #10000;
        $fatal(1, "[%0t ns] Timeout waiting for receiver error detection", $time);
      end
    join_any
    disable malformed_error_wait;
    release can_bus_level;

    begin : malformed_frame_check
      reg rx_error_seen;
      reg receiver_flag_seen;
      reg rec_increment_seen;
      integer cyc;
      rx_error_seen = 1'b0;
      receiver_flag_seen = 1'b0;
      rec_increment_seen = 1'b0;

      for (cyc = 0; cyc < 1000; cyc = cyc + 1) begin
        @(posedge can_clk);
        if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_error_pulse) begin
          rx_error_seen = 1'b1;
        end
        if (can_node1.u_can_ch0.eml_rec == 8'd1)
          rec_increment_seen = 1'b1;
        if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_valid)
          $fatal(1, "[%0t ns] Corrupted frame was delivered", $time);
        if (can_tx_1 === 1'b0 &&
            can_node1.u_can_ch0.u_tx_path_core.u_bsp.state == 5'd16)
          receiver_flag_seen = 1'b1;
        if (rx_error_seen && receiver_flag_seen && rec_increment_seen)
          cyc = 1000;
      end

      if (!rx_error_seen || !receiver_flag_seen || !rec_increment_seen)
        $fatal(1, "[%0t ns] Receiver error handling incomplete: error=%b flag=%b REC=%b",
               $time, rx_error_seen, receiver_flag_seen, rec_increment_seen);
      $display("  -> CRC/form detection, REC increment, error flag, and frame rejection verified!");
    end

    //-------------------------------------------------------------
    // Phase 4: Corrupt a transmitted dominant identifier bit
    //-------------------------------------------------------------
    reset_rtl = 1'b0;
    #500;
    reset_rtl = 1'b1;
    #200;
    apb_write_0(ADDR_MSR,  32'h00000000);
    apb_write_1(ADDR_MSR,  32'h00000000);
    apb_write_0(ADDR_BRPR, 32'h00000000);
    apb_write_1(ADDR_BRPR, 32'h00000000);
    apb_write_0(ADDR_BTR,  32'h00000155);
    apb_write_1(ADDR_BTR,  32'h00000155);
    apb_write_0(ADDR_SRR,  32'h00000002);
    apb_write_1(ADDR_SRR,  32'h00000002);
    #5000;

    $display("[%0t ns] Phase 4: Forcing a TX bit error and checking retry...", $time);
    apb_write_0(ADDR_TX_ID,  32'h00000000);
    apb_write_0(ADDR_TX_DLC, 32'h10000000);
    apb_write_0(ADDR_TX_DW1, 32'h00000000);
    apb_write_0(ADDR_TX_DW2, 32'h00000000);

    begin : tx_fault_test
      reg tx_error_seen;
      reg tx_flag_seen;
      reg tx_tec_seen;
      reg rx_error_seen;
      reg rx_flag_seen;
      reg rx_rec_seen;
      reg retry_received;
      reg tx_done;
      integer cyc;

      tx_error_seen = 1'b0;
      tx_flag_seen = 1'b0;
      tx_tec_seen = 1'b0;
      rx_error_seen = 1'b0;
      rx_flag_seen = 1'b0;
      rx_rec_seen = 1'b0;
      retry_received = 1'b0;
      tx_done = 1'b0;

      fork : inject_and_monitor
        begin : inject_fault
          wait (can_node0.u_can_ch0.u_tx_path_core.u_bsp.tx_active &&
                can_node0.u_can_ch0.u_tx_path_core.u_bsp.state == 5'd2 &&
                can_tx_0 === 1'b0);
          @(negedge can_clk);
          force can_bus_level = 1'b1;
          fork : injected_bit_error_wait
            begin
              wait (can_node0.u_can_ch0.u_tx_path_core.u_bsp.tx_error_pulse === 1'b1);
            end
            begin
              #100000;
              $fatal(1, "[%0t ns] Timed out waiting for injected TX bit-error detection", $time);
            end
          join_any
          disable injected_bit_error_wait;
          release can_bus_level;
        end

        begin : monitor_fault_response
          for (cyc = 0; cyc < 10000; cyc = cyc + 1) begin
            @(posedge can_clk);
            if (can_node0.u_can_ch0.u_tx_path_core.u_bsp.tx_error_pulse)
              tx_error_seen = 1'b1;
            if (can_node0.u_can_ch0.u_tx_path_core.u_bsp.state == 5'd16 &&
                can_tx_0 === 1'b0)
              tx_flag_seen = 1'b1;
            if (can_node0.u_can_ch0.u_eml.tec >= 8'd8)
              tx_tec_seen = 1'b1;
            if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_error_pulse)
              rx_error_seen = 1'b1;
            if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.state == 5'd16 &&
                can_tx_1 === 1'b0)
              rx_flag_seen = 1'b1;
            if (can_node1.u_can_ch0.eml_rec >= 8'd1)
              rx_rec_seen = 1'b1;
            if (tx_error_seen && tx_flag_seen && tx_tec_seen &&
                rx_error_seen && rx_flag_seen && rx_rec_seen)
              cyc = 10000;
          end
        end
      join

      if (!tx_error_seen || !tx_flag_seen || !tx_tec_seen ||
          !rx_error_seen || !rx_flag_seen || !rx_rec_seen)
        $fatal(1, "[%0t ns] TX fault response incomplete: txerr=%b txflag=%b TEC=%b rxerr=%b rxflag=%b REC=%b",
               $time, tx_error_seen, tx_flag_seen, tx_tec_seen,
               rx_error_seen, rx_flag_seen, rx_rec_seen);

      for (cyc = 0; cyc < 10000; cyc = cyc + 1) begin
        @(posedge can_clk);
        if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_valid) begin
          if (can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_idr !== 32'h00000000 ||
              can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dlcr !== 32'h10000000 ||
              can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_frame_dw1r !== 32'h00000000)
            $fatal(1, "[%0t ns] Receiver accepted corrupted data instead of the retransmission",
                   $time);
          retry_received = 1'b1;
        end
        if (can_node0.u_can_ch0.u_tx_path_core.u_bsp.tx_success_pulse)
          tx_done = 1'b1;
        if (retry_received && tx_done)
          cyc = 10000;
      end
      if (!retry_received || !tx_done)
        $fatal(1, "[%0t ns] Retry missing: rx=%b txdone=%b n0_state=%0d n0_rx=%0d active=%b busy=%b avail=%b idle=%b ifs=%0d n0TEC=%0d n1_state=%0d n1_rx=%0d n1REC=%0d",
               $time, retry_received, tx_done,
               can_node0.u_can_ch0.u_tx_path_core.u_bsp.state,
               can_node0.u_can_ch0.u_tx_path_core.u_bsp.rx_state,
               can_node0.u_can_ch0.u_tx_path_core.u_bsp.tx_active,
               can_node0.u_can_ch0.u_tx_path_core.u_bsp.tx_busy,
               can_node0.u_can_ch0.tx_frame_avail,
               can_node0.u_can_ch0.u_tx_path_core.u_bsp.bus_idle,
               can_node0.u_can_ch0.u_tx_path_core.u_bsp.rx_ifs_cnt,
               can_node0.u_can_ch0.eml_tec,
               can_node1.u_can_ch0.u_tx_path_core.u_bsp.state,
               can_node1.u_can_ch0.u_tx_path_core.u_bsp.rx_state,
               can_node1.u_can_ch0.eml_rec);
      @(negedge can_clk);
      if (can_node0.u_can_ch0.u_eml.tec !== 8'd7)
        $fatal(1, "[%0t ns] TEC did not increment for the bit error and decrement on retry success: %0d",
               $time, can_node0.u_can_ch0.u_eml.tec);
      if (can_node1.u_can_ch0.eml_rec !== 8'd0)
        $fatal(1, "[%0t ns] REC did not decrement after successful retry reception: %0d",
               $time, can_node1.u_can_ch0.eml_rec);
      $display("  -> TX error flag, TEC update, RX error response, and valid retry verified!");
    end

    $display("\n=======================================================");
    $display("   DUAL CORE PHYSICAL BUS VERIFICATION PASSED!         ");
    $display("=======================================================\n");

    $finish;
  end
endmodule