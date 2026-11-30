`timescale 1ns/1ps

module error_management_logic (
    input  wire       can_clk,
    input  wire       can_rst_n_sync,
    input  wire       cen,
    input  wire       tx_success,
    input  wire       tx_error,
    input  wire       tx_error_plus8,
    input  wire       arbitration_lost,
    input  wire       rx_success,
    input  wire       rx_error,
    input  wire       rx_error_plus8,
    input  wire       rec_11bit_pulse,
    output reg [7:0]  tec,
    output reg [7:0]  rec,
    output wire [1:0] estat,
    output wire       errwrn,
    output wire       bus_off
);

    reg [8:0] tec_count;
    reg [7:0] boff_rec_cnt;

    wire [1:0] tx_error_events =
        {1'b0, (tx_error && !arbitration_lost)} + {1'b0, tx_error_plus8};
    wire [8:0] tec_error_delta = {4'd0, tx_error_events, 3'b000};
    wire [9:0] tec_error_sum = {1'b0, tec_count} + {1'b0, tec_error_delta};
    wire [4:0] rec_error_delta =
        {4'd0, rx_error} + ({4'd0, rx_error_plus8} << 3);
    wire [8:0] rec_error_sum = {1'b0, rec} + {4'd0, rec_error_delta};

    // TEC is exposed as an 8-bit saturated register, but CAN bus-off begins
    // at an internal TEC value of 256.
    assign bus_off = (tec_count >= 9'd256);
    assign estat = bus_off ? 2'b10 :
                   ((tec_count >= 9'd128) || (rec >= 8'd128)) ? 2'b01 : 2'b00;
    assign errwrn = (tec >= 8'd96) || (rec >= 8'd96);

    always @(posedge can_clk or negedge can_rst_n_sync) begin
        if (!can_rst_n_sync) begin
            tec          <= 8'd0;
            tec_count    <= 9'd0;
            rec          <= 8'd0;
            boff_rec_cnt <= 8'd0;
        end else if (cen && bus_off) begin
            // ISO 11898-1 Rule 12 / DS791: recover to Error Active after 128
            // occurrences of 11 consecutive recessive bits.
            if (rec_11bit_pulse) begin
                if (boff_rec_cnt == 8'd127) begin
                    tec_count    <= 9'd0;
                    tec          <= 8'd0;
                    rec          <= 8'd0;
                    boff_rec_cnt <= 8'd0;
                end else begin
                    boff_rec_cnt <= boff_rec_cnt + 8'd1;
                end
            end
        end else if (cen) begin
            boff_rec_cnt <= 8'd0;

            if (tx_error_events != 2'd0) begin
                if (tec_error_sum >= 10'd256) begin
                    tec_count <= 9'd256;
                    tec       <= 8'hFF;
                end else begin
                    tec_count <= tec_error_sum[8:0];
                    tec       <= tec_error_sum[7:0];
                end
            end else if (tx_success && (tec_count != 9'd0)) begin
                tec_count <= tec_count - 9'd1;
                tec       <= (tec_count > 9'd255) ? 8'hFF : tec_count[7:0] - 8'd1;
            end

            // Separate Rule 1 and +8 events may both apply to one frame event.
            if (rec_error_delta != 5'd0) begin
                if (rec_error_sum > 9'd255)
                    rec <= 8'hFF;
                else
                    rec <= rec_error_sum[7:0];
            end else if (rx_success && (rec != 8'd0)) begin
                if (rec > 8'd127)
                    rec <= 8'd127;
                else
                    rec <= rec - 8'd1;
            end
        end
    end

endmodule
