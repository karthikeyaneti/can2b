`timescale 1ns/1ps

module tb_error_management_logic;
    reg can_clk;
    reg can_rst_n_sync;
    reg cen;
    reg tx_success;
    reg tx_error;
    reg tx_error_plus8;
    reg arbitration_lost;
    reg rx_success;
    reg rx_error;
    reg rx_error_plus8;
    reg rec_11bit_pulse;
    wire [7:0] tec;
    wire [7:0] rec;
    wire [1:0] estat;
    wire errwrn;
    wire bus_off;
    integer errors;
    integer i;

    error_management_logic dut (
        .can_clk(can_clk),
        .can_rst_n_sync(can_rst_n_sync),
        .cen(cen),
        .tx_success(tx_success),
        .tx_error(tx_error),
        .tx_error_plus8(tx_error_plus8),
        .arbitration_lost(arbitration_lost),
        .rx_success(rx_success),
        .rx_error(rx_error),
        .rx_error_plus8(rx_error_plus8),
        .rec_11bit_pulse(rec_11bit_pulse),
        .tec(tec),
        .rec(rec),
        .estat(estat),
        .errwrn(errwrn),
        .bus_off(bus_off)
    );

    always #5 can_clk = ~can_clk;

    task automatic pulse_tx_error;
        input arbitration;
        begin
            @(negedge can_clk);
            tx_error = 1'b1;
            arbitration_lost = arbitration;
            @(negedge can_clk);
            tx_error = 1'b0;
            arbitration_lost = 1'b0;
        end
    endtask

    task automatic pulse_rx_error;
        begin
            @(negedge can_clk);
            rx_error = 1'b1;
            @(negedge can_clk);
            rx_error = 1'b0;
        end
    endtask

    task automatic pulse_tx_error_plus8;
        begin
            @(negedge can_clk);
            tx_error_plus8 = 1'b1;
            @(negedge can_clk);
            tx_error_plus8 = 1'b0;
        end
    endtask

    task automatic pulse_rx_error_plus8;
        begin
            @(negedge can_clk);
            rx_error_plus8 = 1'b1;
            @(negedge can_clk);
            rx_error_plus8 = 1'b0;
        end
    endtask

    task automatic pulse_rx_success;
        begin
            @(negedge can_clk);
            rx_success = 1'b1;
            @(negedge can_clk);
            rx_success = 1'b0;
        end
    endtask

    task automatic pulse_recovery_sequence;
        begin
            @(negedge can_clk);
            rec_11bit_pulse = 1'b1;
            @(negedge can_clk);
            rec_11bit_pulse = 1'b0;
        end
    endtask

    initial begin
        can_clk = 1'b0;
        can_rst_n_sync = 1'b0;
        cen = 1'b1;
        tx_success = 1'b0;
        tx_error = 1'b0;
        tx_error_plus8 = 1'b0;
        arbitration_lost = 1'b0;
        rx_success = 1'b0;
        rx_error = 1'b0;
        rx_error_plus8 = 1'b0;
        rec_11bit_pulse = 1'b0;
        errors = 0;

        repeat (2) @(posedge can_clk);
        can_rst_n_sync = 1'b1;

        for (i = 0; i < 31; i = i + 1)
            pulse_tx_error(1'b0);
        if (tec !== 8'd248 || bus_off !== 1'b0 || estat !== 2'b01) begin
            $display("[TB ERROR] TEC=248 boundary: tec=%0d bus_off=%b estat=%b", tec, bus_off, estat);
            errors = errors + 1;
        end

        pulse_tx_error(1'b1);
        if (tec !== 8'd248) begin
            $display("[TB ERROR] Arbitration loss changed TEC: tec=%0d", tec);
            errors = errors + 1;
        end
        @(negedge can_clk);
        tx_success = 1'b1;
        @(negedge can_clk);
        tx_success = 1'b0;
        if (tec !== 8'd247) begin
            $display("[TB ERROR] Successful TX decrement: tec=%0d", tec);
            errors = errors + 1;
        end

        pulse_tx_error(1'b0);
        if (tec !== 8'd255 || bus_off !== 1'b0) begin
            $display("[TB ERROR] TEC=255 boundary: tec=%0d bus_off=%b", tec, bus_off);
            errors = errors + 1;
        end
        pulse_tx_error(1'b0);
        if (tec !== 8'hFF || bus_off !== 1'b1 || estat !== 2'b10) begin
            $display("[TB ERROR] Bus-off boundary: tec=%0d bus_off=%b estat=%b internal=%0d",
                     tec, bus_off, estat, dut.tec_count);
            errors = errors + 1;
        end

        pulse_rx_error();
        if (tec !== 8'hFF || rec !== 8'd0 || bus_off !== 1'b1) begin
            $display("[TB ERROR] Bus-off counters changed: tec=%0d rec=%0d", tec, rec);
            errors = errors + 1;
        end
        for (i = 0; i < 127; i = i + 1)
            pulse_recovery_sequence();
        if (bus_off !== 1'b1) begin
            $display("[TB ERROR] Recovered before 128 sequences");
            errors = errors + 1;
        end
        pulse_recovery_sequence();
        if (tec !== 8'd0 || rec !== 8'd0 || bus_off !== 1'b0 || estat !== 2'b00) begin
            $display("[TB ERROR] Recovery boundary: tec=%0d rec=%0d bus_off=%b estat=%b",
                     tec, rec, bus_off, estat);
            errors = errors + 1;
        end

        pulse_tx_error_plus8();
        if (tec !== 8'd8) begin
            $display("[TB ERROR] Additional transmitter +8 rule: tec=%0d", tec);
            errors = errors + 1;
        end
        pulse_rx_error_plus8();
        if (rec !== 8'd8) begin
            $display("[TB ERROR] Receiver +8 rule: rec=%0d", rec);
            errors = errors + 1;
        end
        for (i = 0; i < 8; i = i + 1)
            pulse_rx_success();
        if (rec !== 8'd0) begin
            $display("[TB ERROR] REC did not return to zero after +8 test: rec=%0d", rec);
            errors = errors + 1;
        end

        @(negedge can_clk);
        tx_error = 1'b1;
        tx_error_plus8 = 1'b1;
        tx_success = 1'b1;
        rx_error = 1'b1;
        rx_error_plus8 = 1'b1;
        rx_success = 1'b1;
        @(negedge can_clk);
        tx_error = 1'b0;
        tx_error_plus8 = 1'b0;
        tx_success = 1'b0;
        rx_error = 1'b0;
        rx_error_plus8 = 1'b0;
        rx_success = 1'b0;
        if (tec !== 8'd24 || rec !== 8'd9) begin
            $display("[TB ERROR] Simultaneous TX/RX error events lost increments: tec=%0d rec=%0d",
                     tec, rec);
            errors = errors + 1;
        end
        pulse_rx_success();
        if (rec !== 8'd8 || tec !== 8'd24) begin
            $display("[TB ERROR] Success event was not correctly prioritized after overlap: tec=%0d rec=%0d",
                     tec, rec);
            errors = errors + 1;
        end

        pulse_rx_error();
        if (rec !== 8'd9) begin
            $display("[TB ERROR] REC increment: rec=%0d", rec);
            errors = errors + 1;
        end
        pulse_rx_success();
        if (rec !== 8'd8) begin
            $display("[TB ERROR] REC success decrement: rec=%0d", rec);
            errors = errors + 1;
        end

        // Continue threshold checks from zero without relying on unrelated
        // receive-success state from the overlap test.
        for (i = 0; i < 8; i = i + 1)
            pulse_rx_success();
        if (rec !== 8'd0) begin
            $display("[TB ERROR] REC did not clear before warning-threshold test: rec=%0d", rec);
            errors = errors + 1;
        end

        for (i = 0; i < 95; i = i + 1)
            pulse_rx_error();
        if (rec !== 8'd95 || errwrn !== 1'b0) begin
            $display("[TB ERROR] Error-warning pre-threshold: rec=%0d errwrn=%b", rec, errwrn);
            errors = errors + 1;
        end
        pulse_rx_error();
        if (rec !== 8'd96 || errwrn !== 1'b1) begin
            $display("[TB ERROR] Error-warning threshold: rec=%0d errwrn=%b", rec, errwrn);
            errors = errors + 1;
        end
        for (i = 0; i < 34; i = i + 1)
            pulse_rx_error();
        if (rec !== 8'd130 || estat !== 2'b01) begin
            $display("[TB ERROR] REC passive threshold: rec=%0d estat=%b", rec, estat);
            errors = errors + 1;
        end
        pulse_rx_success();
        if (rec !== 8'd127 || estat !== 2'b00) begin
            $display("[TB ERROR] REC >127 successful-receive recovery: rec=%0d estat=%b", rec, estat);
            errors = errors + 1;
        end

        pulse_rx_error();
        @(negedge can_clk);
        cen = 1'b0;
        repeat (2) @(negedge can_clk);
        if (rec !== 8'd128) begin
            $display("[TB ERROR] Counter reset while disabled: rec=%0d", rec);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("ERROR MANAGEMENT LOGIC TEST PASSED");
        else begin
            $display("ERROR MANAGEMENT LOGIC TEST FAILED: %0d errors", errors);
            $fatal(1, "Error management testbench failed");
        end
        $finish;
    end
endmodule
