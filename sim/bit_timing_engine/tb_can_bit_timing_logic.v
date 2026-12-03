`timescale 1ns / 1ps

module tb_can_bit_timing_logic;
    reg can_clk = 1'b0;
    reg can_rst_n_sync = 1'b0;
    reg config_mode = 1'b1;
    reg tq_tick = 1'b0;
    reg [3:0] tseg1 = 4'd3;
    reg [2:0] tseg2 = 3'd3;
    reg [1:0] sjw = 2'd1;
    reg rx_sync = 1'b1;
    reg bus_idle = 1'b0;
    reg tx_active = 1'b0;
    reg tx_start_of_frame = 1'b0;
    reg tx_bit = 1'b1;

    wire hard_sync_pulse;
    wire resync_pulse;
    wire sample_point;
    wire sampled_bit;
    wire bit_tick;
    integer idle_sample_count = 0;

    can_bit_timing_logic dut (
        .can_clk(can_clk),
        .can_rst_n_sync(can_rst_n_sync),
        .config_mode(config_mode),
        .tq_tick(tq_tick),
        .tseg1(tseg1),
        .tseg2(tseg2),
        .sjw(sjw),
        .rx_sync(rx_sync),
        .bus_idle(bus_idle),
        .tx_active(tx_active),
        .tx_start_of_frame(tx_start_of_frame),
        .tx_bit(tx_bit),
        .hard_sync_pulse(hard_sync_pulse),
        .resync_pulse(resync_pulse),
        .sample_point(sample_point),
        .sampled_bit(sampled_bit),
        .bit_tick(bit_tick)
    );

    always #5 can_clk = ~can_clk;

    always @(posedge can_clk)
        if (sample_point)
            idle_sample_count = idle_sample_count + 1;

    task automatic pulse_tq;
        begin
            @(negedge can_clk);
            tq_tick = 1'b1;
            @(posedge can_clk);
            #1;
            tq_tick = 1'b0;
        end
    endtask

    task automatic falling_edge;
        begin
            @(negedge can_clk);
            rx_sync = 1'b0;
            @(posedge can_clk);
            #1;
            @(negedge can_clk);
            rx_sync = 1'b1;
            @(posedge can_clk);
            #1;
        end
    endtask

    task automatic configure_and_sync(
        input [3:0] seg1_value,
        input [2:0] seg2_value,
        input [1:0] sjw_value
    );
        begin
            can_rst_n_sync = 1'b0;
            config_mode = 1'b1;
            tq_tick = 1'b0;
            rx_sync = 1'b1;
            bus_idle = 1'b0;
            tx_active = 1'b0;
            tx_start_of_frame = 1'b0;
            tx_bit = 1'b1;
            tseg1 = seg1_value;
            tseg2 = seg2_value;
            sjw = sjw_value;
            repeat (2) @(negedge can_clk);
            can_rst_n_sync = 1'b1;
            repeat (2) @(posedge can_clk);
            config_mode = 1'b0;
            @(negedge can_clk);
            tx_start_of_frame = 1'b1;
            @(posedge can_clk);
            #1;
            tx_start_of_frame = 1'b0;
            if (dut.present_seg !== 2'b01 || hard_sync_pulse)
                $fatal(1, "Transmit SOF did not produce a single hard sync");
        end
    endtask

    task automatic complete_first_bit(
        input integer seg1_tqs,
        input integer seg2_tqs
    );
        integer n;
        begin
            pulse_tq();
            for (n = 0; n < seg1_tqs; n = n + 1)
                pulse_tq();
            if (!sample_point || sampled_bit !== 1'b1)
                $fatal(1, "Sample point did not occur at the configured TSEG1 boundary");
            for (n = 0; n < seg2_tqs; n = n + 1)
                pulse_tq();
            if (!bit_tick || dut.present_seg !== 2'b01)
                $fatal(1, "Bit boundary did not occur at the configured TSEG2 boundary");
        end
    endtask

    integer n;

    initial begin
`ifdef VCD_FILE
        $dumpfile(`VCD_FILE);
`else
        $dumpfile("tb_can_bit_timing_logic.vcd");
`endif
        $dumpvars(0, tb_can_bit_timing_logic);

        repeat (2) @(posedge can_clk);

        configure_and_sync(4'd3, 3'd3, 2'd1);
        complete_first_bit(4, 4);

        pulse_tq();
        pulse_tq();
        falling_edge();
        pulse_tq();
        if (!resync_pulse || dut.cur_tseg1 !== 5'd6 ||
            dut.present_seg !== 2'b10)
            $fatal(1, "Late TSEG1 edge was not stretched by the configured SJW");
        for (n = 0; n < 4; n = n + 1)
            pulse_tq();
        if (!sample_point)
            $fatal(1, "Late-edge TSEG1 stretch did not end at six TQs");

        configure_and_sync(4'd15, 3'd7, 2'd3);
        complete_first_bit(16, 8);
        pulse_tq();
        for (n = 0; n < 4; n = n + 1)
            pulse_tq();
        falling_edge();
        pulse_tq();
        if (!resync_pulse || dut.cur_tseg1 !== 5'd20 ||
            dut.present_seg !== 2'b10)
            $fatal(1, "Maximum TSEG1 resynchronization exceeded or missed its clamp");
        for (n = 0; n < 15; n = n + 1)
            pulse_tq();
        if (!sample_point)
            $fatal(1, "Maximum adjusted TSEG1 did not terminate at 20 TQs");

        configure_and_sync(4'd3, 3'd7, 2'd3);
        complete_first_bit(4, 8);
        pulse_tq();
        for (n = 0; n < 4; n = n + 1)
            pulse_tq();
        falling_edge();
        pulse_tq();
        if (!resync_pulse || dut.cur_tseg2 !== 5'd4 ||
            dut.present_seg !== 2'b11)
            $fatal(1, "Early TSEG2 edge was not shortened by the configured SJW");
        for (n = 0; n < 3; n = n + 1)
            pulse_tq();
        if (!bit_tick)
            $fatal(1, "Shortened TSEG2 did not end at four TQs");

        configure_and_sync(4'd0, 3'd0, 2'd3);
        if (dut.tseg1_eff !== 5'd1 || dut.tseg2_eff !== 5'd1 ||
            dut.sjw_eff !== 5'd1)
            $fatal(1, "Minimum segments or SJW clamping are incorrect");
        complete_first_bit(1, 1);

        tx_active = 1'b1;
        tx_bit = 1'b0;
        falling_edge();
        pulse_tq();
        if (resync_pulse || hard_sync_pulse)
            $fatal(1, "Dominant edge while transmitting dominant caused resynchronization");

        configure_and_sync(4'd3, 3'd3, 2'd1);
        complete_first_bit(4, 4);
        @(negedge can_clk);
        bus_idle = 1'b1;
        for (n = 0; n < 9; n = n + 1)
            pulse_tq();
        n = idle_sample_count;
        for (integer idle_tq = 0; idle_tq < 9; idle_tq = idle_tq + 1)
            pulse_tq();
        if (idle_sample_count != n + 1 || dut.present_seg !== 2'b00)
            $fatal(1, "BTL stopped sampling while the bus was idle");

        $display("BIT TIMING LOGIC TEST PASSED");
        $finish;
    end
endmodule
