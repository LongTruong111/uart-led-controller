`timescale 1ns/1ps

module led_controller #(
    parameter integer BLINK_HALF_CYCLES = 25_000_000
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       byte_valid,
    input  logic [7:0] rx_data,
    output logic       led_out
);
    typedef enum logic [1:0] {MODE_OFF, MODE_ON, MODE_BLINK} led_mode_t;
    localparam integer COUNTER_WIDTH =
        (BLINK_HALF_CYCLES > 1) ? $clog2(BLINK_HALF_CYCLES) : 1;
    localparam logic [COUNTER_WIDTH-1:0] BLINK_LAST = BLINK_HALF_CYCLES - 1;

    led_mode_t mode_q, requested_mode;
    logic accept_command;
    logic [COUNTER_WIDTH-1:0] blink_counter_q;
    logic blink_phase_q;

    // Giải mã byte ASCII bằng mạch tổ hợp.
    always_comb begin
        requested_mode = mode_q;
        accept_command = byte_valid;

        case (rx_data)
            8'h30: requested_mode = MODE_OFF;
            8'h31: requested_mode = MODE_ON;
            8'h32: requested_mode = MODE_BLINK;
            default: accept_command = 1'b0;
        endcase
    end

    // Lệnh hợp lệ được ưu tiên hơn việc đảo pha nhấp nháy.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mode_q          <= MODE_OFF;
            blink_counter_q <= '0;
            blink_phase_q   <= 1'b0;
        end else if (accept_command) begin
            mode_q          <= requested_mode;
            blink_counter_q <= '0;
            blink_phase_q   <= 1'b0;
        end else if (mode_q == MODE_BLINK) begin
            if (blink_counter_q == BLINK_LAST) begin
                blink_counter_q <= '0;
                blink_phase_q   <= !blink_phase_q;
            end else begin
                blink_counter_q <= blink_counter_q + 1'b1;
            end
        end
    end

    assign led_out = (mode_q == MODE_ON) ||
                     ((mode_q == MODE_BLINK) && blink_phase_q);
endmodule
