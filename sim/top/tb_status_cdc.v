`timescale 1ns / 1ps

module tb_status_cdc;
    reg pclk = 1'b0;
    reg can_clk = 1'b0;
    reg presetn = 1'b0;
    reg can_resetn = 1'b0;

    reg [11:0] paddr = 12'd0;
    reg psel = 1'b0;
    reg penable = 1'b0;
    reg pwrite = 1'b0;
    reg [31:0] pwdata = 32'd0;
    reg [3:0] pstrb = 4'hF;
    reg [2:0] pprot = 3'd0;
    wire [31:0] prdata;
    wire pready;
    wire pslverr;
    wire can_tx;
    wire can_irq;

    reg drive_status = 1'b0;
    reg [7:0] source_tec = 8'd0;
    reg [7:0] source_rec = 8'hFF;
    reg [1:0] source_estat = 2'b00;
    reg [7:0] captured_tec;
    reg [7:0] captured_rec;
    reg [1:0] captured_estat;
    integer wait_cycles;
    integer i;

    always #5 pclk = ~pclk;
    always #7 can_clk = ~can_clk;

    can_top dut (
        .s_apb_pclk(pclk),
        .s_apb_presetn(presetn),
        .can_clk(can_clk),
        .can_resetn(can_resetn),
        .s_apb_paddr(paddr),
        .s_apb_psel(psel),
        .s_apb_penable(penable),
        .s_apb_pwrite(pwrite),
        .s_apb_pwdata(pwdata),
        .s_apb_pstrb(pstrb),
        .s_apb_pprot(pprot),
        .s_apb_prdata(prdata),
        .s_apb_pready(pready),
        .s_apb_pslverr(pslverr),
        .can_rx(1'b1),
        .can_tx(can_tx),
        .can_irq(can_irq)
    );

    always @(negedge can_clk) begin
        if (drive_status) begin
            source_tec = source_tec + 8'd1;
            source_rec = ~source_tec;
            source_estat = source_tec[1:0];
            force dut.u_can_ch0.eml_tec = source_tec;
            force dut.u_can_ch0.eml_rec = source_rec;
            force dut.u_can_ch0.eml_estat = source_estat;
        end
    end

    always @(posedge can_clk) begin
        if (dut.u_can_ch0.status_req_sync_can &&
            !dut.u_can_ch0.status_req_seen_can) begin
            captured_tec = dut.u_can_ch0.eml_tec;
            captured_rec = dut.u_can_ch0.eml_rec;
            captured_estat = dut.u_can_ch0.eml_estat;
        end
    end

    task automatic read_apb(
        input [11:0] addr,
        output reg [31:0] data,
        output integer waited
    );
        integer timeout;
        begin
            @(negedge pclk);
            paddr = addr;
            pwrite = 1'b0;
            psel = 1'b1;
            penable = 1'b0;
            @(negedge pclk);
            penable = 1'b1;

            timeout = 0;
            waited = 0;
            while (timeout < 100) begin
                @(posedge pclk);
                if (pready === 1'b1) begin
                    data = prdata;
                    if (pslverr !== 1'b0)
                        $fatal(1, "APB read 0x%03h returned PSLVERR", addr);
                    timeout = 100;
                end else begin
                    timeout = timeout + 1;
                    waited = waited + 1;
                end
            end
            if (pready !== 1'b1)
                $fatal(1, "APB read 0x%03h timed out", addr);
            @(negedge pclk);
            psel = 1'b0;
            penable = 1'b0;
        end
    endtask

    reg [31:0] read_data;

    initial begin
`ifdef VCD_FILE
        $dumpfile(`VCD_FILE);
`else
        $dumpfile("tb_status_cdc.vcd");
`endif
        $dumpvars(0, tb_status_cdc);

        #31;
        presetn = 1'b1;
        can_resetn = 1'b1;
        repeat (6) @(posedge can_clk);
        drive_status = 1'b1;
        repeat (3) @(posedge can_clk);

        for (i = 0; i < 12; i = i + 1) begin
            read_apb(12'h010, read_data, wait_cycles);
            if ((read_data[7:0] ^ read_data[15:8]) !== 8'hFF)
                $fatal(1, "ECR returned a torn TEC/REC pair: %08h", read_data);
            if (read_data[7:0] !== captured_tec ||
                read_data[15:8] !== captured_rec)
                $fatal(1, "ECR did not return the captured pair: got=%08h expected=%02h_%02h",
                       read_data, captured_rec, captured_tec);
            if (read_data[31:16] !== 16'd0)
                $fatal(1, "ECR reserved bits were not zero: %08h", read_data);
            if (wait_cycles < 2)
                $fatal(1, "ECR read did not wait for the CAN-domain snapshot");

            read_apb(12'h018, read_data, wait_cycles);
            if (read_data[8:7] !== read_data[24:23])
                $fatal(1, "SR ESTAT mirrors differ in the snapshot: %08h", read_data);
            if (read_data[8:7] !== captured_estat)
                $fatal(1, "SR did not return the captured ESTAT value");
            if (wait_cycles < 2)
                $fatal(1, "SR read did not wait for the CAN-domain snapshot");
        end

        drive_status = 1'b0;
        release dut.u_can_ch0.eml_tec;
        release dut.u_can_ch0.eml_rec;
        release dut.u_can_ch0.eml_estat;

        $display("STATUS CDC TEST PASSED");
        $finish;
    end
endmodule
