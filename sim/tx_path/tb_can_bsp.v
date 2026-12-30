`timescale 1ns / 1ps

module tb_can_bsp;

    reg         can_clk;
    reg         can_rst_n_sync;

    wire        sample_point;
    wire        sampled_bit_wire;
    wire        bit_tick;
    wire        tx_active;
    wire        bus_idle;
    wire        can_tx_bit;

    reg         tx_frame_avail;
    reg  [28:0] tx_rd_id;
    reg         tx_rd_ide;
    reg         tx_rd_rtr;
    reg  [3:0]  tx_rd_dlc;
    reg  [63:0] tx_rd_data;
    wire        tx_rd_en;

    wire        crc_clear;
    wire        crc_update_en;
    wire        crc_bit_in;
    wire [14:0] crc_value;

    wire        tx_success_pulse;
    wire        tx_error_pulse;
    wire        tx_error_count_pulse;
    wire        tx_arblst_pulse;
    wire        rx_ok_pulse;
    wire        tx_busy;

    wire [7:0]  tec;
    wire [7:0]  rec;
    wire [1:0]  estat;
    wire        errwrn;
    wire        bus_off_w;
    wire        err_acker;
    wire        err_berr;
    wire        err_ster;
    wire        err_fmer;
    wire        err_crcer;
    wire        rec_11bit_pulse;
    wire        rx_error_pulse;
    wire        tx_error_plus8_pulse;
    wire        rx_error_plus8_pulse;
    wire        passive_err_dom;

    wire        destuff_en;
    wire        destuff_reset;
    wire        rx_frame_valid;
    wire [31:0] rx_frame_idr;
    wire [31:0] rx_frame_dlcr;
    wire [31:0] rx_frame_dw1r;
    wire [31:0] rx_frame_dw2r;

    integer errors = 0;
    integer i;
    reg [7:0] tec_before;
    reg [7:0] rec_before;

    // RX path connections
    wire destuffed_bit_out;
    wire destuffed_bit_valid;
    wire stuff_bit_dropped;
    wire stuff_error;

    // Instantiate DUT (can_bsp)
    can_bsp u_bsp (
        .can_clk            (can_clk),
        .can_rst_n_sync     (can_rst_n_sync),
        .sample_point       (sample_point),
        .sampled_bit        (sampled_bit_wire),
        .bit_tick           (bit_tick),
        .tx_active          (tx_active),
        .bus_idle           (bus_idle),
        .can_tx_bit         (can_tx_bit),

        .cen                (1'b1),
        .lback_mode         (1'b0),
        .sleep_mode         (1'b0),

        .tx_frame_avail     (tx_frame_avail),
        .tx_rd_id           (tx_rd_id),
        .tx_rd_ide          (tx_rd_ide),
        .tx_rd_rtr          (tx_rd_rtr),
        .tx_rd_dlc          (tx_rd_dlc),
        .tx_rd_data         (tx_rd_data),
        .tx_rd_en           (tx_rd_en),

        .crc_clear          (crc_clear),
        .crc_update_en      (crc_update_en),
        .crc_bit_in         (crc_bit_in),
        .crc_value          (crc_value),

        .destuffed_bit_out  (destuffed_bit_out),
        .destuffed_bit_valid(destuffed_bit_valid),
        .stuff_bit_dropped  (stuff_bit_dropped),
        .stuff_error        (stuff_error),
        .destuff_en         (destuff_en),
        .destuff_reset      (destuff_reset),

        .rx_frame_valid     (rx_frame_valid),
        .rx_frame_idr       (rx_frame_idr),
        .rx_frame_dlcr      (rx_frame_dlcr),
        .rx_frame_dw1r      (rx_frame_dw1r),
        .rx_frame_dw2r      (rx_frame_dw2r),

        .tx_success_pulse   (tx_success_pulse),
        .tx_error_pulse     (tx_error_pulse),
        .tx_arblst_pulse    (tx_arblst_pulse),
        .rx_ok_pulse        (rx_ok_pulse),
        .tx_busy            (tx_busy),

        .estat              (estat),
        .bus_off            (bus_off_w),

        .err_acker          (err_acker),
        .err_berr           (err_berr),
        .err_ster           (err_ster),
        .err_fmer           (err_fmer),
        .err_crcer          (err_crcer),
        .rec_11bit_pulse    (rec_11bit_pulse),
        .rx_error_pulse     (rx_error_pulse),
        .tx_error_plus8_pulse(tx_error_plus8_pulse),
        .rx_error_plus8_pulse(rx_error_plus8_pulse),
        .passive_err_dom    (passive_err_dom),
        .tx_error_count_pulse(tx_error_count_pulse)
    );

    error_management_logic u_error_management (
        .can_clk(can_clk),
        .can_rst_n_sync(can_rst_n_sync),
        .cen(1'b1),
        .tx_success(tx_success_pulse),
        .tx_error(tx_error_count_pulse),
        .tx_error_plus8(tx_error_plus8_pulse),
        .arbitration_lost(tx_arblst_pulse),
        .rx_success(rx_ok_pulse),
        .rx_error(rx_error_pulse),
        .rx_error_plus8(rx_error_plus8_pulse),
        .rec_11bit_pulse(rec_11bit_pulse),
        .tec(tec),
        .rec(rec),
        .estat(estat),
        .errwrn(errwrn),
        .bus_off(bus_off_w)
    );

    // Instantiate CRC Generator
    crc_gen u_crc_gen (
        .can_clk        (can_clk),
        .can_rst_n_sync (can_rst_n_sync),
        .bit_in         (crc_bit_in),
        .bit_in_valid   (crc_update_en),
        .bit_in_ready   (),
        .crc_clear      (crc_clear),
        .crc_update_en  (crc_update_en),
        .crc_emit_en    (1'b0),
        .bit_out        (),
        .bit_out_valid  (),
        .crc_emit_done  (),
        .crc_value      (crc_value)
    );

    // Bit De-stuffer for RX engine
    bit_destuff u_destuff (
        .can_clk            (can_clk),
        .can_rst_n_sync     (can_rst_n_sync),
        .sample_point       (sample_point),
        .destuff_en         (destuff_en),
        .destuff_reset      (destuff_reset),
        .raw_bit_in         (sampled_bit_wire),
        .destuffed_bit_out   (destuffed_bit_out),
        .destuffed_bit_valid (destuffed_bit_valid),
        .stuff_bit_dropped   (stuff_bit_dropped),
        .stuff_error         (stuff_error)
    );

    // 100MHz clock (10ns period)
    always #5 can_clk = ~can_clk;

    // Bit timing generator: 1 bit = 10 clock cycles (100ns)
    reg [3:0] tq_counter;
    reg       sample_point_reg;
    reg       bit_tick_reg;
    reg       auto_ack;
    reg       force_arblst;
    reg       force_bit_err;
    reg       comp_drive_en;
    reg       comp_tx_bit;

    assign sample_point = sample_point_reg;
    assign bit_tick     = bit_tick_reg;

    always @(posedge can_clk) begin
        if (!can_rst_n_sync) begin
            tq_counter       <= 4'd0;
            sample_point_reg <= 1'b0;
            bit_tick_reg     <= 1'b0;
        end else begin
            sample_point_reg <= 1'b0;
            bit_tick_reg     <= 1'b0;

            if (tq_counter == 4'd6) begin
                sample_point_reg <= 1'b1;
                tq_counter       <= tq_counter + 4'd1;
            end else if (tq_counter == 4'd9) begin
                bit_tick_reg <= 1'b1;
                tq_counter   <= 4'd0;
            end else begin
                tq_counter <= tq_counter + 4'd1;
            end
        end
    end

    // Physical CAN Bus Transceiver wire model
    wire bus_ack_slot = (u_bsp.state == 5'd12); // ST_ACK_SLOT
    assign sampled_bit_wire = comp_drive_en  ? (can_tx_bit & comp_tx_bit) :
                              force_arblst   ? 1'b0 :
                              force_bit_err  ? ~can_tx_bit :
                              bus_ack_slot   ? (auto_ack ? 1'b0 : 1'b1) :
                                               can_tx_bit;

    // Helper task to wait for frame transmission completion
    task automatic wait_for_completion(output success, output error, output arblst);
        integer timeout;
        begin
            timeout = 0;
            success = 0;
            error   = 0;
            arblst  = 0;

            while (!success && !error && !arblst && timeout < 20000) begin
                @(posedge can_clk);
                if (tx_success_pulse) success = 1;
                if (tx_error_pulse)   error   = 1;
                if (tx_arblst_pulse)  arblst  = 1;
                timeout = timeout + 1;
            end

            if (timeout >= 20000) begin
                $display("[TB ERROR] Timeout waiting for frame completion!");
                errors = errors + 1;
            end
        end
    endtask

    task inject_sample_point(input reg bus_bit);
        begin
            force u_bsp.sample_point = 1'b1;
            force u_bsp.sampled_bit = bus_bit;
            force u_bsp.bit_tick = 1'b0;
            @(posedge can_clk);
            #1;
            force u_bsp.sample_point = 1'b0;
            release u_bsp.sampled_bit;
            release u_bsp.bit_tick;
            @(posedge can_clk);
            #1;
        end
    endtask

    task start_pending_error_flag;
        begin
            @(negedge can_clk);
            force u_bsp.bit_tick = 1'b1;
            @(posedge can_clk);
            #1;
            force u_bsp.bit_tick = 1'b0;
            @(posedge can_clk);
            #1;
            release u_bsp.bit_tick;
        end
    endtask

    reg done_succ, done_err, done_arb;

    initial begin
`ifdef VCD_FILE
        $dumpfile(`VCD_FILE);
`else
        $dumpfile("tb_can_bsp.vcd");
`endif
        $dumpvars(0, tb_can_bsp);

        can_clk        = 0;
        can_rst_n_sync = 0;
        tx_frame_avail = 0;
        tx_rd_id       = 0;
        tx_rd_ide      = 0;
        tx_rd_rtr      = 0;
        tx_rd_dlc      = 0;
        tx_rd_data     = 0;
        auto_ack       = 1;
        force_arblst   = 0;
        force_bit_err  = 0;
        comp_drive_en  = 0;
        comp_tx_bit    = 1;

        // Reset
        #30;
        @(posedge can_clk);
        can_rst_n_sync = 1;
        @(posedge can_clk);

        //-------------------------------------------------------------
        // Test 1: Standard CAN 2.0A Frame (ID=0x555, DLC=1, Data=0xAA)
        //-------------------------------------------------------------
        $display("[TB] Test 1: Transmitting Standard CAN 2.0A Frame (ID=0x555, DLC=1, Data=0xAA)...");
        @(posedge can_clk);
        tx_rd_id       <= 29'h555;
        tx_rd_ide      <= 1'b0;
        tx_rd_rtr      <= 1'b0;
        tx_rd_dlc      <= 4'd1;
        tx_rd_data     <= 64'hAA00_0000_0000_0000;
        tx_frame_avail <= 1'b1;

        wait_for_completion(done_succ, done_err, done_arb);
        if (done_succ && !done_err && !done_arb) begin
            $display("[TB] Test 1: Standard Frame Transmitted SUCCESSFULLY!");
        end else begin
            $display("[TB ERROR] Test 1 FAILED! succ=%b err=%b arb=%b", done_succ, done_err, done_arb);
            errors = errors + 1;
        end

        tx_frame_avail <= 1'b0;
        repeat (20) @(posedge can_clk);

        //-------------------------------------------------------------
        // Test 2: Standard CAN Frame with Stuffing (ID=0x000)
        //-------------------------------------------------------------
        $display("[TB] Test 2: Transmitting Standard CAN Frame with Bit Stuffing (ID=0x000)...");
        @(posedge can_clk);
        tx_rd_id       <= 29'h000;
        tx_rd_ide      <= 1'b0;
        tx_rd_rtr      <= 1'b0;
        tx_rd_dlc      <= 4'd1;
        tx_rd_data     <= 64'h0000_0000_0000_0000;
        tx_frame_avail <= 1'b1;

        wait_for_completion(done_succ, done_err, done_arb);
        if (done_succ && !done_err && !done_arb) begin
            $display("[TB] Test 2: Stuffed Frame Transmitted SUCCESSFULLY!");
        end else begin
            $display("[TB ERROR] Test 2 FAILED! succ=%b err=%b arb=%b", done_succ, done_err, done_arb);
            errors = errors + 1;
        end

        tx_frame_avail <= 1'b0;
        repeat (20) @(posedge can_clk);

        //-------------------------------------------------------------
        // Test 3: Extended CAN 2.0B Frame
        //-------------------------------------------------------------
        $display("[TB] Test 3: Transmitting Extended CAN 2.0B Frame (ID=0x1234567, DLC=2)...");
        @(posedge can_clk);
        tx_rd_id       <= 29'h01234567;
        tx_rd_ide      <= 1'b1;
        tx_rd_rtr      <= 1'b0;
        tx_rd_dlc      <= 4'd2;
        tx_rd_data     <= 64'h1234_0000_0000_0000;
        tx_frame_avail <= 1'b1;

        wait_for_completion(done_succ, done_err, done_arb);
        if (done_succ && !done_err && !done_arb) begin
            $display("[TB] Test 3: Extended Frame Transmitted SUCCESSFULLY!");
        end else begin
            $display("[TB ERROR] Test 3 FAILED! succ=%b err=%b arb=%b", done_succ, done_err, done_arb);
            errors = errors + 1;
        end

        tx_frame_avail <= 1'b0;
        repeat (20) @(posedge can_clk);

        //-------------------------------------------------------------
        // Test 4: Remote Frame (RTR=1, DLC=4)
        //-------------------------------------------------------------
        $display("[TB] Test 4: Transmitting Remote Frame (RTR=1, DLC=4)...");
        @(posedge can_clk);
        tx_rd_id       <= 29'h321;
        tx_rd_ide      <= 1'b0;
        tx_rd_rtr      <= 1'b1;
        tx_rd_dlc      <= 4'd4;
        tx_rd_data     <= 64'h0;
        tx_frame_avail <= 1'b1;

        wait_for_completion(done_succ, done_err, done_arb);
        if (done_succ && !done_err && !done_arb) begin
            $display("[TB] Test 4: Remote Frame Transmitted SUCCESSFULLY!");
        end else begin
            $display("[TB ERROR] Test 4 FAILED! succ=%b err=%b arb=%b", done_succ, done_err, done_arb);
            errors = errors + 1;
        end

        tx_frame_avail <= 1'b0;
        repeat (20) @(posedge can_clk);

        //-------------------------------------------------------------
        // Test 5: Arbitration Loss -> Continue RX -> ACK -> Retransmit
        //-------------------------------------------------------------
        $display("[TB] Test 5: Testing Arbitration Loss, RX Continuation, and Retransmission...");
        begin : test5_arb_rx
            // Competing frame: Std ID=0x2AA (bit 10=0), RTR=0, IDE=0, r0=0, DLC=1, Data=0x5A
            reg [26:0] raw_hdr_data;
            reg [14:0] crc_val;
            reg        crc_d;
            reg        last_b;
            integer    run_c;
            integer    idx;
            reg        seen_arblst;
            reg        seen_rx_ok;
            reg        seen_ack_by_dut;
            reg [31:0] cap_idr, cap_dlcr, cap_dw1r;

            // Build 27 raw bits: SOF(0), ID[10:0]=0x2AA, RTR(0), IDE(0), r0(0), DLC(0001), DATA(0x5A)
            raw_hdr_data = {1'b0, 11'h2AA, 1'b0, 1'b0, 1'b0, 4'd1, 8'h5A};
            crc_val = 15'd0;
            for (idx = 26; idx >= 0; idx = idx - 1) begin
                crc_d = raw_hdr_data[idx] ^ crc_val[14];
                crc_val = {crc_val[13:0], 1'b0};
                if (crc_d) crc_val = crc_val ^ 15'h4599;
            end

            // Start the competing-frame scenario with a clean receiver state.
            tx_frame_avail <= 1'b0;
            comp_drive_en   = 1'b0;
            @(negedge can_clk);
            can_rst_n_sync = 1'b0;
            repeat (3) @(negedge can_clk);
            can_rst_n_sync = 1'b1;
            repeat (3) @(posedge can_clk);
            if (u_bsp.rx_state !== 5'd0)
                $fatal(1, "Test 5 setup failed: RX FSM is not idle after reset");
            u_bsp.bus_integrated = 1'b1;

            // Wait until u_bsp is idle, then queue 0x555 (bit 10=1 -> loses to 0x2AA)
            @(posedge can_clk);
            tx_rd_id       <= 29'h555;
            tx_rd_ide      <= 1'b0;
            tx_rd_rtr      <= 1'b0;
            tx_rd_dlc      <= 4'd1;
            tx_rd_data     <= 64'hAA00_0000_0000_0000;
            tx_frame_avail <= 1'b1;

            // Wait for u_bsp to enter ST_SOF (state == 1)
            while (u_bsp.state != 5'd1) @(posedge can_clk);

            comp_drive_en   = 1'b1;
            comp_tx_bit     = 1'b0; // SOF
            last_b          = 1'b0;
            run_c           = 1;
            seen_arblst     = 1'b0;
            seen_rx_ok      = 1'b0;
            seen_ack_by_dut = 1'b0;

            // Monitor pulses while driving the competing frame on bit_tick boundaries
            fork
                begin : drive_comp_frame
                    reg [41:0] full_stuffed_src;
                    integer    k;
                    full_stuffed_src = {raw_hdr_data, crc_val};
                    // SOF (k=41) is already driven; step through k=40..0
                    for (k = 40; k >= 0; k = k - 1) begin
                        @(posedge can_clk);
                        while (!bit_tick) @(posedge can_clk);
                        if (run_c == 5) begin
                            comp_tx_bit = ~last_b;
                            last_b      = ~last_b;
                            run_c       = 1;
                            @(posedge can_clk);
                            while (!bit_tick) @(posedge can_clk);
                        end
                        comp_tx_bit = full_stuffed_src[k];
                        if (full_stuffed_src[k] == last_b)
                            run_c = run_c + 1;
                        else begin
                            last_b = full_stuffed_src[k];
                            run_c  = 1;
                        end
                    end

                    // CRC Delimiter (recessive)
                    @(posedge can_clk); while (!bit_tick) @(posedge can_clk);
                    comp_tx_bit = 1'b1;

                    // ACK Slot (competing TX drives recessive; DUT must drive dominant!)
                    @(posedge can_clk); while (!bit_tick) @(posedge can_clk);
                    comp_tx_bit = 1'b1;
                    // Check DUT ACK at sample_point
                    @(posedge can_clk); while (!sample_point) @(posedge can_clk);
                    if (can_tx_bit == 1'b0) seen_ack_by_dut = 1'b1;

                    // ACK Delimiter (recessive)
                    @(posedge can_clk); while (!bit_tick) @(posedge can_clk);
                    comp_tx_bit = 1'b1;

                    // EOF (7 recessive bits)
                    repeat (7) begin
                        @(posedge can_clk); while (!bit_tick) @(posedge can_clk);
                        comp_tx_bit = 1'b1;
                    end

                    // Release competing driver after EOF bit_tick
                    @(posedge can_clk); while (!bit_tick) @(posedge can_clk);
                    comp_drive_en = 1'b0;
                    comp_tx_bit   = 1'b1;
                end

                begin : monitor_arb_rx
                    integer m;
                    for (m = 0; m < 1500; m = m + 1) begin
                        @(posedge can_clk);
                        if (tx_arblst_pulse) begin
                            seen_arblst = 1'b1;
                            if (u_bsp.rx_state == 5'd0) begin
                                $display("[TB ERROR] Test 5: rx_state reset to RX_IDLE on arbitration loss!");
                                errors = errors + 1;
                            end
                            if (tx_active !== 1'b0 || tx_busy !== 1'b0 || err_berr !== 1'b0 || tec !== 8'd0) begin
                                $display("[TB ERROR] Test 5: Bad state on arblst: tx_active=%b tx_busy=%b err_berr=%b tec=%0d",
                                         tx_active, tx_busy, err_berr, tec);
                                errors = errors + 1;
                            end
                        end
                        if (rx_ok_pulse && !seen_rx_ok) begin
                            seen_rx_ok = 1'b1;
                            cap_idr    = rx_frame_idr;
                            cap_dlcr   = rx_frame_dlcr;
                            cap_dw1r   = rx_frame_dw1r;
                        end
                    end
                end
            join

            if (!seen_arblst) begin
                $display("[TB ERROR] Test 5: tx_arblst_pulse never asserted!");
                errors = errors + 1;
            end
            if (!seen_ack_by_dut) begin
                $display("[TB ERROR] Test 5: DUT did not ACK the winning frame!");
                errors = errors + 1;
            end
            if (!seen_rx_ok) begin
                $display("[TB ERROR] Test 5: DUT did not receive the winning frame after arbitration loss!");
                errors = errors + 1;
            end else if (cap_idr !== 32'h5540_0000 || cap_dlcr !== 32'h1000_0000 || cap_dw1r !== 32'h5A00_0000) begin
                $display("[TB ERROR] Test 5: Received frame mismatch! IDR=%h DLCR=%h DW1R=%h",
                         cap_idr, cap_dlcr, cap_dw1r);
                errors = errors + 1;
            end

            // Now tx_frame_avail is still 1 -> verify DUT retransmits 0x555 and succeeds!
            wait_for_completion(done_succ, done_err, done_arb);
            if (done_succ && !done_err && !done_arb && seen_arblst &&
                seen_ack_by_dut && seen_rx_ok &&
                cap_idr === 32'h5540_0000 && cap_dlcr === 32'h1000_0000 &&
                cap_dw1r === 32'h5A00_0000) begin
                $display("[TB] Test 5: Arbitration Loss + RX Continuation + ACK + Retransmission PASSED!");
            end else begin
                $display("[TB ERROR] Test 5 Retransmit FAILED! succ=%b err=%b arb=%b", done_succ, done_err, done_arb);
                errors = errors + 1;
            end
        end

        tx_frame_avail <= 1'b0;
        repeat (20) @(posedge can_clk);

        //-------------------------------------------------------------
        // Test 6: ACK Error Detection
        //-------------------------------------------------------------
        $display("[TB] Test 6: Testing ACK Error Detection (No ACK on bus)...");
        auto_ack       <= 1'b0;
        @(posedge can_clk);
        tx_rd_id       <= 29'h123;
        tx_rd_ide      <= 1'b0;
        tx_rd_rtr      <= 1'b0;
        tx_rd_dlc      <= 4'd1;
        tx_rd_data     <= 64'h5500_0000_0000_0000;
        tx_frame_avail <= 1'b1;

        wait_for_completion(done_succ, done_err, done_arb);
        if (done_err && !done_succ) begin
            $display("[TB] Test 6: ACK Error Detected & Error Flag Generated as Expected!");
        end else begin
            $display("[TB ERROR] Test 6 FAILED! succ=%b err=%b arb=%b", done_succ, done_err, done_arb);
            errors = errors + 1;
        end

        tx_frame_avail <= 1'b0;
        repeat (180) @(posedge can_clk);
        if (tec !== 8'd8) begin
            $display("[TB ERROR] Test 6 TEC not owned by error-management logic: tec=%0d", tec);
            errors = errors + 1;
        end

        //-------------------------------------------------------------
        // Test 7: Error-passive ACK exception and dominant-bit condition
        //-------------------------------------------------------------
        $display("[TB] Test 7: Testing Error-Passive ACK error counter rules...");
        for (i = 0; i < 15; i = i + 1) begin
            @(posedge can_clk);
            tx_rd_id       <= 29'h123;
            tx_rd_ide      <= 1'b0;
            tx_rd_rtr      <= 1'b0;
            tx_rd_dlc      <= 4'd1;
            tx_rd_data     <= 64'h5500_0000_0000_0000;
            tx_frame_avail <= 1'b1;
            wait_for_completion(done_succ, done_err, done_arb);
            tx_frame_avail <= 1'b0;
            repeat (180) @(posedge can_clk);
        end
        if (tec !== 8'd128 || estat !== 2'b01) begin
            $display("[TB ERROR] Failed to reach Error Passive: tec=%0d estat=%b", tec, estat);
            errors = errors + 1;
        end

        tec_before = tec;
        @(posedge can_clk);
        tx_frame_avail <= 1'b1;
        wait_for_completion(done_succ, done_err, done_arb);
        tx_frame_avail <= 1'b0;
        repeat (180) @(posedge can_clk);
        if (tec !== tec_before || passive_err_dom !== 1'b0) begin
            $display("[TB ERROR] Passive ACK without dominant bit changed TEC: before=%0d after=%0d dom=%b",
                     tec_before, tec, passive_err_dom);
            errors = errors + 1;
        end

        tec_before = tec;
        @(posedge can_clk);
        tx_frame_avail <= 1'b1;
        wait_for_completion(done_succ, done_err, done_arb);
        tx_frame_avail <= 1'b0;
        comp_drive_en = 1'b1;
        comp_tx_bit = 1'b0;
        repeat (12) @(posedge can_clk);
        comp_drive_en = 1'b0;
        comp_tx_bit = 1'b1;
        repeat (180) @(posedge can_clk);
        if (tec !== (tec_before + 8'd8) || passive_err_dom !== 1'b1) begin
            $display("[TB ERROR] Passive ACK with dominant bit did not increment TEC: before=%0d after=%0d dom=%b",
                     tec_before, tec, passive_err_dom);
            errors = errors + 1;
        end

        //-------------------------------------------------------------
        // Test 8: Receiver-detected CRC error aborts the frame
        //-------------------------------------------------------------
        $display("[TB] Test 8: Receiver CRC error emits a passive error flag...");
        force u_bsp.rx_state = 5'd11;
        force u_bsp.rx_crc_error = 1'b1;
        force u_bsp.bit_tick = 1'b0;
        @(posedge sample_point);
        @(posedge can_clk);
        #1;
        if (!rx_error_pulse || !u_bsp.error_flag_start_pending ||
            u_bsp.state === 5'd16 || can_tx_bit !== 1'b1) begin
            $display("[TB ERROR] RX CRC error handling: rx_error=%b tx_state=%0d tx_bit=%b rec=%0d",
                     rx_error_pulse, u_bsp.state, can_tx_bit, rec);
            errors = errors + 1;
        end
        release u_bsp.rx_state;
        release u_bsp.rx_crc_error;
        @(posedge can_clk);
        #1;
        release u_bsp.bit_tick;
        start_pending_error_flag();
        if (u_bsp.state !== 5'd16) begin
            $display("[TB ERROR] RX CRC error flag did not start at a bit boundary");
            errors = errors + 1;
        end
        @(posedge can_clk);
        #1;
        if (rec !== 8'd1) begin
            $display("[TB ERROR] RX CRC error did not increment REC: rec=%0d", rec);
            errors = errors + 1;
        end
        repeat (300) @(posedge can_clk);
        if (u_bsp.state !== 5'd0 || tx_success_pulse) begin
            $display("[TB ERROR] RX error recovery did not return idle cleanly: state=%0d tx_success=%b",
                     u_bsp.state, tx_success_pulse);
            errors = errors + 1;
        end

        //-------------------------------------------------------------
        // Test 9: Reserved-bit, SRR, and DLC compatibility
        //-------------------------------------------------------------
        $display("[TB] Test 9: Reserved-bit, SRR, and DLC compatibility...");
        @(negedge can_clk);
        u_bsp.rx_state = 5'd7;
        u_bsp.rx_bit_cnt = 6'd0;
        u_bsp.rx_error_counted = 1'b0;
        u_bsp.rx_ifs_cnt = 2'd0;
        force u_bsp.destuffed_bit_valid = 1'b1;
        force u_bsp.destuffed_bit_out = 1'b1;
        force u_bsp.bit_tick = 1'b0;
        @(posedge can_clk);
        #1;
        if (rx_error_pulse || err_fmer || u_bsp.error_flag_start_pending ||
            u_bsp.rx_state !== 5'd8) begin
            $display("[TB ERROR] Recessive reserved bit was not tolerated");
            errors = errors + 1;
        end
        release u_bsp.destuffed_bit_valid;
        release u_bsp.destuffed_bit_out;
        release u_bsp.bit_tick;
        repeat (300) @(posedge can_clk);

        @(negedge can_clk);
        u_bsp.rx_state = 5'd8;
        u_bsp.rx_bit_cnt = 6'd0;
        u_bsp.rx_dlc_reg = 4'b1000;
        u_bsp.rx_error_counted = 1'b0;
        u_bsp.rx_ifs_cnt = 2'd0;
        u_bsp.err_fmer = 1'b0;
        force u_bsp.destuffed_bit_valid = 1'b1;
        force u_bsp.destuffed_bit_out = 1'b1;
        force u_bsp.bit_tick = 1'b0;
        @(posedge can_clk);
        #1;
        if (rx_error_pulse || err_fmer || u_bsp.error_flag_start_pending ||
            u_bsp.rx_state !== 5'd9 || u_bsp.rx_eff_dlc !== 4'd8) begin
            $display("[TB ERROR] DLC=9 was not accepted and clamped to 8 bytes");
            errors = errors + 1;
        end
        release u_bsp.destuffed_bit_valid;
        release u_bsp.destuffed_bit_out;
        release u_bsp.bit_tick;
        @(negedge can_clk);
        u_bsp.rx_state = 5'd0;
        repeat (300) @(posedge can_clk);

        @(negedge can_clk);
        u_bsp.rx_state = 5'd4;
        u_bsp.rx_srr_rtr = 1'b0;
        u_bsp.rx_error_counted = 1'b0;
        u_bsp.rx_ifs_cnt = 2'd0;
        u_bsp.err_fmer = 1'b0;
        force u_bsp.destuffed_bit_valid = 1'b1;
        force u_bsp.destuffed_bit_out = 1'b1;
        force u_bsp.bit_tick = 1'b0;
        @(posedge can_clk);
        #1;
        if (rx_error_pulse || err_fmer || u_bsp.error_flag_start_pending ||
            u_bsp.rx_state !== 5'd5) begin
            $display("[TB ERROR] Recessive extended-frame SRR was not tolerated");
            errors = errors + 1;
        end
        release u_bsp.destuffed_bit_valid;
        release u_bsp.destuffed_bit_out;
        release u_bsp.bit_tick;
        @(negedge can_clk);
        u_bsp.rx_state = 5'd0;
        repeat (300) @(posedge can_clk);

        @(negedge can_clk);
        u_bsp.rx_state = 5'd0;
        u_bsp.rx_ifs_cnt = 2'd0;
        u_bsp.rx_data_reg = 64'hDEADBEEF_01234567;
        u_bsp.error_flag_start_pending = 1'b0;
        force u_bsp.sample_point = 1'b1;
        force u_bsp.sampled_bit = 1'b0;
        force u_bsp.bit_tick = 1'b0;
        @(posedge can_clk);
        #1;
        if (u_bsp.rx_data_reg !== 64'd0) begin
            $display("[TB ERROR] RX data register was not cleared at frame start");
            errors = errors + 1;
        end
        release u_bsp.sample_point;
        release u_bsp.sampled_bit;
        release u_bsp.bit_tick;
        @(negedge can_clk);
        u_bsp.rx_state = 5'd0;
        repeat (300) @(posedge can_clk);

        //-------------------------------------------------------------
        // Test 10: Error detected on a bit boundary starts its flag immediately
        //-------------------------------------------------------------
        $display("[TB] Test 10: Same-cycle error and bit-boundary handling...");
        rec_before = rec;
        @(negedge can_clk);
        u_bsp.rx_state = 5'd11;
        u_bsp.rx_error_counted = 1'b0;
        u_bsp.rx_ifs_cnt = 2'd0;
        force u_bsp.rx_crc_error = 1'b1;
        force u_bsp.sample_point = 1'b1;
        force u_bsp.sampled_bit = 1'b1;
        force u_bsp.bit_tick = 1'b1;
        @(posedge can_clk);
        #1;
        if (!rx_error_pulse || u_bsp.state !== 5'd16 ||
            u_bsp.error_flag_start_pending || !tx_active ||
            can_tx_bit !== (u_bsp.error_flag_passive ? 1'b1 : 1'b0)) begin
            $display("[TB ERROR] Coincident error/bit-tick: pulse=%b state=%0d pending=%b active=%b passive=%b txbit=%b",
                     rx_error_pulse, u_bsp.state, u_bsp.error_flag_start_pending,
                     tx_active, u_bsp.error_flag_passive, can_tx_bit);
            errors = errors + 1;
        end
        release u_bsp.rx_crc_error;
        release u_bsp.sample_point;
        release u_bsp.sampled_bit;
        release u_bsp.bit_tick;
        @(posedge can_clk);
        #1;
        if (rec !== (rec_before + 8'd1)) begin
            $display("[TB ERROR] Coincident receiver error did not increment REC: rec=%0d", rec);
            errors = errors + 1;
        end
        repeat (300) @(posedge can_clk);

        //-------------------------------------------------------------
        // Test 11: Error delimiter requires eight consecutive recessive bits
        //-------------------------------------------------------------
        $display("[TB] Test 11: Error delimiter requires eight consecutive recessive bits...");
        force u_bsp.rx_state = 5'd0;
        force u_bsp.rx_ifs_cnt = 2'd3;
        @(negedge can_clk);
        u_bsp.state = 5'd17;
        u_bsp.error_delim_rec_count = 4'd0;
        u_bsp.tx_active = 1'b1;
        for (i = 0; i < 3; i = i + 1)
            inject_sample_point(1'b1);
        inject_sample_point(1'b0);
        for (i = 0; i < 7; i = i + 1)
            inject_sample_point(1'b1);
        if (u_bsp.state !== 5'd17 || u_bsp.error_delim_rec_count !== 4'd7) begin
            $display("[TB ERROR] Error delimiter did not reset its recessive count");
            errors = errors + 1;
        end
        inject_sample_point(1'b1);
        if (u_bsp.state !== 5'd15) begin
            $display("[TB ERROR] Error delimiter did not end after eight consecutive recessive bits");
            errors = errors + 1;
        end
        @(negedge can_clk);
        u_bsp.state = 5'd0;
        u_bsp.tx_active = 1'b0;

        //-------------------------------------------------------------
        // Test 12: Fault confinement Rules 2, 4, 5 and 6
        //-------------------------------------------------------------
        $display("[TB] Test 12: Error-flag bit and dominant-run counter rules...");

        tec_before = tec;
        force u_bsp.state = 5'd16;
        force u_bsp.error_flag_passive = 1'b0;
        force u_bsp.error_flag_transmitter = 1'b1;
        inject_sample_point(1'b1);
        if (tec !== (tec_before + 8'd8)) begin
            $display("[TB ERROR] Rule 4 TX +8: before=%0d after=%0d", tec_before, tec);
            errors = errors + 1;
        end

        rec_before = rec;
        force u_bsp.error_flag_transmitter = 1'b0;
        inject_sample_point(1'b1);
        if (rec !== (rec_before + 8'd8)) begin
            $display("[TB ERROR] Rule 5 RX +8: before=%0d after=%0d", rec_before, rec);
            errors = errors + 1;
        end

        rec_before = rec;
        force u_bsp.state = 5'd17;
        @(negedge can_clk);
        u_bsp.error_flag_monitor_active = 1'b1;
        u_bsp.error_delim_first_sample = 1'b1;
        u_bsp.dominant_after_flag_count = 5'd0;
        inject_sample_point(1'b0);
        if (rec !== (rec_before + 8'd8)) begin
            $display("[TB ERROR] Rule 2 first dominant +8: before=%0d after=%0d",
                     rec_before, rec);
            errors = errors + 1;
        end

        tec_before = tec;
        force u_bsp.error_flag_transmitter = 1'b1;
        force u_bsp.error_flag_passive = 1'b0;
        @(negedge can_clk);
        u_bsp.error_delim_first_sample = 1'b0;
        u_bsp.dominant_after_flag_count = 5'd0;
        force u_bsp.error_flag_monitor_active = 1'b1;
        for (i = 0; i < 22; i = i + 1) begin
            inject_sample_point(1'b0);
        end
        if (tec !== (tec_before + 8'd16)) begin
            $display("[TB ERROR] Rule 6 active run increments: before=%0d after=%0d count=%0d monitor=%b state=%0d loop=%0d",
                     tec_before, tec, u_bsp.dominant_after_flag_count,
                     u_bsp.error_flag_monitor_active, u_bsp.state, i);
            errors = errors + 1;
        end

        rec_before = rec;
        force u_bsp.error_flag_transmitter = 1'b0;
        force u_bsp.error_flag_passive = 1'b1;
        @(negedge can_clk);
        u_bsp.dominant_after_flag_count = 5'd0;
        for (i = 0; i < 16; i = i + 1)
            inject_sample_point(1'b0);
        if (rec !== (rec_before + 8'd16)) begin
            $display("[TB ERROR] Rule 6 passive run increments: before=%0d after=%0d count=%0d monitor=%b state=%0d",
                     rec_before, rec, u_bsp.dominant_after_flag_count,
                     u_bsp.error_flag_monitor_active, u_bsp.state);
            errors = errors + 1;
        end

        force u_bsp.state = 5'd0;
        force u_bsp.error_flag_monitor_active = 1'b0;
        force u_bsp.sample_point = 1'b0;
        force u_bsp.sampled_bit = 1'b1;
        force u_bsp.bit_tick = 1'b0;
        repeat (2) @(posedge can_clk);
        release u_bsp.state;
        release u_bsp.error_flag_monitor_active;
        release u_bsp.error_flag_passive;
        release u_bsp.error_flag_transmitter;
        release u_bsp.rx_state;
        release u_bsp.rx_ifs_cnt;
        release u_bsp.sample_point;
        release u_bsp.sampled_bit;
        release u_bsp.bit_tick;
        @(negedge can_clk);
        u_bsp.state = 5'd0;
        u_bsp.rx_state = 5'd0;
        u_bsp.tx_active = 1'b0;
        u_bsp.error_flag_monitor_active = 1'b0;

        //-------------------------------------------------------------
        // Test 13: Arbitration stuff-bit exception does not increment TEC
        //-------------------------------------------------------------
        $display("[TB] Test 13: Arbitration stuff-bit exception...");
        tec_before = tec;
        @(negedge can_clk);
        u_bsp.state = 5'd2;
        u_bsp.tx_active = 1'b1;
        u_bsp.insert_stuff = 1'b1;
        u_bsp.last_stuff_bit = 1'b0;
        force u_bsp.sampled_bit = 1'b0;
        force u_bsp.bit_tick = 1'b0;
        force u_bsp.sample_point = 1'b1;
        @(posedge can_clk);
        #1;
        if (!tx_error_pulse || tx_error_count_pulse ||
            !u_bsp.error_flag_start_pending || u_bsp.state !== 5'd2) begin
            $display("[TB ERROR] Arbitration stuff-bit exception handling: tx_error=%b count=%b state=%0d",
                     tx_error_pulse, tx_error_count_pulse, u_bsp.state);
            errors = errors + 1;
        end
        force u_bsp.sample_point = 1'b0;
        @(posedge can_clk);
        #1;
        if (tec !== tec_before) begin
            $display("[TB ERROR] Arbitration stuff-bit exception changed TEC: before=%0d after=%0d",
                     tec_before, tec);
            errors = errors + 1;
        end
        start_pending_error_flag();
        if (u_bsp.state !== 5'd16) begin
            $display("[TB ERROR] Arbitration exception flag did not start at a bit boundary");
            errors = errors + 1;
        end

        force u_bsp.error_flag_monitor_active = 1'b0;
        force u_bsp.sampled_bit = 1'b1;
        force u_bsp.bit_tick = 1'b0;
        repeat (2) @(posedge can_clk);
        release u_bsp.error_flag_passive;
        release u_bsp.error_flag_transmitter;
        release u_bsp.rx_ifs_cnt;
        release u_bsp.sample_point;
        release u_bsp.sampled_bit;
        release u_bsp.bit_tick;

        //-------------------------------------------------------------
        // Test 14: Standard RTR CRC & IDE bit regression (ID=0x080, DLC=1)
        //-------------------------------------------------------------
        $display("[TB] Test 14: Standard RTR CRC generation & IDE=0 check...");
        begin : test14_std_rtr_crc
            reg        saw_ide_crc_upd;
            reg        saw_crc_seq;
            reg        saw_rx_ok;
            reg [14:0] cap_tx_crc;
            reg [31:0] cap_idr;
            integer    cyc14;

            can_rst_n_sync <= 1'b0;
            tx_frame_avail <= 1'b0;
            repeat (4) @(posedge can_clk);
            can_rst_n_sync <= 1'b1;
            repeat (4) @(posedge can_clk);

            tx_rd_id       <= 29'h080;
            tx_rd_ide      <= 1'b0;
            tx_rd_rtr      <= 1'b1;
            tx_rd_dlc      <= 4'd1;
            tx_rd_data     <= 64'd0;
            tx_frame_avail <= 1'b1;
            force u_bsp.lback_mode = 1'b1;

            saw_ide_crc_upd = 1'b0;
            saw_crc_seq     = 1'b0;
            saw_rx_ok       = 1'b0;
            cap_tx_crc      = 15'd0;
            cap_idr         = 32'd0;

            for (cyc14 = 0; cyc14 < 10000; cyc14 = cyc14 + 1) begin
                @(posedge can_clk);
                if (u_bsp.state == 5'd4 && crc_update_en) begin
                    saw_ide_crc_upd = 1'b1;
                    if (crc_bit_in !== 1'b0) begin
                        $display("[TB ERROR] Test 14: crc_bit_in=%b during ST_IDE for std RTR (expected 0)",
                                 crc_bit_in);
                        errors = errors + 1;
                    end
                end
                if (u_bsp.state == 5'd10 && !saw_crc_seq) begin
                    saw_crc_seq = 1'b1;
                    cap_tx_crc  = crc_value;
                end
                if (rx_ok_pulse && !saw_rx_ok) begin
                    saw_rx_ok = 1'b1;
                    cap_idr   = rx_frame_idr;
                end
                if (tx_success_pulse) begin
                    cyc14 = 10000;
                end
            end

            release u_bsp.lback_mode;
            tx_frame_avail <= 1'b0;

            if (!saw_ide_crc_upd) begin
                $display("[TB ERROR] Test 14: never observed crc_update_en in ST_IDE");
                errors = errors + 1;
            end
            if (!saw_crc_seq || cap_tx_crc !== 15'h2A59) begin
                $display("[TB ERROR] Test 14: CRC mismatch: got=0x%04h expected=0x2a59",
                         cap_tx_crc);
                errors = errors + 1;
            end
            if (!saw_rx_ok || cap_idr !== 32'h1000_0001) begin
                $display("[TB ERROR] Test 14: STD RTR RX IDR mismatch: rx_ok=%b idr=0x%08h (expected 0x10000001)",
                         saw_rx_ok, cap_idr);
                errors = errors + 1;
            end
        end

        //-------------------------------------------------------------
        // Test 15: Same-cycle tx_error_detected + bit_tick at ST_EOF[0]
        //-------------------------------------------------------------
        $display("[TB] Test 15: Same-cycle TX error + bit_tick at ST_EOF[0]...");
        begin : test15_eof_err_tick
            can_rst_n_sync <= 1'b0;
            repeat (3) @(posedge can_clk);
            can_rst_n_sync <= 1'b1;
            repeat (2) @(posedge can_clk);

            @(negedge can_clk);
            u_bsp.state                  = 5'd14; // ST_EOF
            u_bsp.bit_cnt                = 6'd0;
            u_bsp.tx_active              = 1'b1;
            u_bsp.tx_busy                = 1'b1;
            u_bsp.error_flag_transmitter = 1'b0;
            u_bsp.error_flag_start_pending = 1'b0;
            force u_bsp.sampled_bit  = 1'b0; // dominant during EOF[0] -> bit error
            force u_bsp.sample_point = 1'b1;
            force u_bsp.bit_tick     = 1'b1;
            @(posedge can_clk);
            #1;
            if (u_bsp.state !== 5'd16 || tx_rd_en !== 1'b0 || tx_busy !== 1'b1 || err_berr !== 1'b1) begin
                $display("[TB ERROR] Test 15: state=%0d tx_rd_en=%b tx_busy=%b err_berr=%b",
                         u_bsp.state, tx_rd_en, tx_busy, err_berr);
                errors = errors + 1;
            end
            release u_bsp.sampled_bit;
            release u_bsp.sample_point;
            release u_bsp.bit_tick;
        end

        //-------------------------------------------------------------
        // Summary
        //-------------------------------------------------------------
        repeat (10) @(posedge can_clk);
        if (errors == 0) begin
            $display("\n=======================================================");
            $display("   ALL CAN_BSP TESTS PASSED SUCCESSFULLY!              ");
            $display("=======================================================\n");
        end else begin
            $display("\n=======================================================");
            $display("   CAN_BSP TESTS FAILED WITH %0d ERRORS!               ", errors);
            $display("=======================================================\n");
            $fatal(1, "CAN_BSP testbench failed with %0d errors", errors);
        end

        $finish;
    end

endmodule
