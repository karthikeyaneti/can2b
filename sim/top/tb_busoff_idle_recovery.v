`timescale 1ns/1ps

module tb_busoff_idle_recovery;
    localparam [11:0] ADDR_SRR  = 12'h000;
    localparam [11:0] ADDR_BRPR = 12'h008;
    localparam [11:0] ADDR_BTR  = 12'h00C;

    reg pclk = 1'b0;
    reg can_clk = 1'b0;
    reg presetn = 1'b0;
    reg can_resetn = 1'b0;
    reg [11:0] paddr = 12'd0;
    reg psel = 1'b0;
    reg penable = 1'b0;
    reg pwrite = 1'b0;
    reg [31:0] pwdata = 32'd0;
    wire [31:0] prdata;
    wire pready;
    wire pslverr;
    wire irq;
    wire can_tx;
    integer recovery_events = 0;
    integer timeout;

    can_top dut (
        .s_apb_pclk(pclk), .s_apb_presetn(presetn),
        .can_clk(can_clk), .can_resetn(can_resetn),
        .s_apb_paddr(paddr), .s_apb_psel(psel), .s_apb_penable(penable),
        .s_apb_pwrite(pwrite), .s_apb_pwdata(pwdata), .s_apb_pstrb(4'hF),
        .s_apb_pprot(3'b0), .s_apb_prdata(prdata), .s_apb_pready(pready),
        .s_apb_pslverr(pslverr), .can_rx(1'b1), .can_tx(can_tx),
        .can_irq(irq)
    );

    always #5 pclk = ~pclk;
    always #6.25 can_clk = ~can_clk;

    always @(posedge can_clk)
        if (dut.u_can_ch0.bsp_rec_11bit_pulse &&
            dut.u_can_ch0.eml_bus_off)
            recovery_events = recovery_events + 1;

    task automatic apb_write(input [11:0] address, input [31:0] data);
        begin
            @(negedge pclk);
            paddr = address;
            pwdata = data;
            pwrite = 1'b1;
            psel = 1'b1;
            penable = 1'b0;
            @(negedge pclk);
            penable = 1'b1;
            while (!pready)
                @(negedge pclk);
            @(negedge pclk);
            psel = 1'b0;
            penable = 1'b0;
            pwrite = 1'b0;
        end
    endtask

    initial begin
        repeat (8) @(posedge pclk);
        presetn = 1'b1;
        can_resetn = 1'b1;
        apb_write(ADDR_BRPR, 32'd0);
        apb_write(ADDR_BTR, 32'h155);
        apb_write(ADDR_SRR, 32'h2);

        timeout = 0;
        while (!dut.u_can_ch0.u_tx_path_core.u_bsp.bus_integrated &&
               timeout < 5000) begin
            @(posedge can_clk);
            timeout = timeout + 1;
        end
        if (!dut.u_can_ch0.u_tx_path_core.u_bsp.bus_integrated)
            $fatal(1, "Bus did not integrate after 11 recessive bits");

        @(negedge can_clk);
        force dut.u_can_ch0.u_eml.tec_count = 9'd256;
        @(negedge can_clk);
        release dut.u_can_ch0.u_eml.tec_count;
        if (!dut.u_can_ch0.eml_bus_off)
            $fatal(1, "Bus-Off injection did not assert");

        timeout = 0;
        while (dut.u_can_ch0.eml_bus_off && timeout < 30000) begin
            @(posedge can_clk);
            timeout = timeout + 1;
        end
        if (dut.u_can_ch0.eml_bus_off ||
            dut.u_can_ch0.u_eml.tec !== 8'd0 ||
            recovery_events < 128)
            $fatal(1, "Idle-bus recovery failed: off=%b TEC=%0d recoveries=%0d",
                   dut.u_can_ch0.eml_bus_off, dut.u_can_ch0.u_eml.tec,
                   recovery_events);

        $display("BUS-OFF IDLE RECOVERY TEST PASSED (%0d recessive sequences)",
                 recovery_events);
        $finish;
    end
endmodule
