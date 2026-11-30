`timescale 1ns/1ps

// Bộ nhận UART cố định ở 9.600 baud, 8 data bits, không parity, 1 Stop bit.
module uart_rx #(
    parameter integer CLK_HZ = 50_000_000
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       rx_pin,
    output logic [7:0] rx_data,
    output logic       rx_done,
    output logic       frame_err
);
    localparam integer BAUD = 9_600;
    localparam integer BIT_CYCLES = (CLK_HZ + BAUD / 2) / BAUD;
    localparam integer HALF_BIT_CYCLES = BIT_CYCLES / 2;
    localparam integer TIMER_WIDTH = (BIT_CYCLES > 1) ? $clog2(BIT_CYCLES) : 1;
    localparam logic [TIMER_WIDTH-1:0] BIT_LAST = BIT_CYCLES - 1;
    localparam logic [TIMER_WIDTH-1:0] HALF_BIT_LAST = HALF_BIT_CYCLES - 1;

    typedef enum logic [2:0] {
        RX_IDLE, RX_START, RX_DATA, RX_STOP, RX_WAIT_HIGH
    } rx_state_t;

    rx_state_t state_q;
    logic rx_meta_q, rx_sync_q;
    logic [TIMER_WIDTH-1:0] timer_q;
    logic [2:0] bit_index_q;
    logic [7:0] data_q;

    // Đồng bộ tín hiệu UART bất đồng bộ qua hai flip-flop.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_meta_q <= 1'b1;
            rx_sync_q <= 1'b1;
        end else begin
            rx_meta_q <= rx_pin;
            rx_sync_q <= rx_meta_q;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q     <= RX_IDLE;
            timer_q     <= '0;
            bit_index_q <= '0;
            data_q      <= '0;
            rx_data     <= '0;
            rx_done     <= 1'b0;
            frame_err   <= 1'b0;
        end else begin
            // Báo kết quả nhận trong một chu kỳ clock.
            rx_done   <= 1'b0;
            frame_err <= 1'b0;

            case (state_q)
                RX_IDLE: begin
                    if (!rx_sync_q) begin
                        timer_q <= '0;
                        state_q <= RX_START;
                    end
                end

                RX_START: begin
                    // Kiểm tra lại gần giữa Start bit để loại xung thấp ngắn.
                    if (timer_q == HALF_BIT_LAST) begin
                        timer_q     <= '0;
                        bit_index_q <= '0;
                        if (!rx_sync_q)
                            state_q <= RX_DATA;
                        else
                            state_q <= RX_IDLE;
                    end else begin
                        timer_q <= timer_q + 1'b1;
                    end
                end

                RX_DATA: begin
                    // Lấy mẫu từng data bit, bắt đầu từ bit thấp nhất D0.
                    if (timer_q == BIT_LAST) begin
                        timer_q <= '0;
                        data_q[bit_index_q] <= rx_sync_q;
                        if (bit_index_q == 3'd7)
                            state_q <= RX_STOP;
                        else
                            bit_index_q <= bit_index_q + 1'b1;
                    end else begin
                        timer_q <= timer_q + 1'b1;
                    end
                end

                RX_STOP: begin
                    if (timer_q == BIT_LAST) begin
                        timer_q   <= '0;
                        rx_data   <= data_q;
                        rx_done   <= 1'b1;
                        frame_err <= !rx_sync_q;
                        if (rx_sync_q)
                            state_q <= RX_IDLE;
                        else
                            state_q <= RX_WAIT_HIGH;
                    end else begin
                        timer_q <= timer_q + 1'b1;
                    end
                end

                RX_WAIT_HIGH: begin
                    // Sau frame lỗi, đợi đường truyền trở lại mức nghỉ.
                    if (rx_sync_q)
                        state_q <= RX_IDLE;
                end

                default: state_q <= RX_IDLE;
            endcase
        end
    end
endmodule
