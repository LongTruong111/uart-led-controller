`timescale 1ns/1ps

module tb_uart_led;
    localparam integer CLK_HZ = 50_000_000;
    localparam integer CLK_PERIOD_NS = 20;
    localparam integer UART_BIT_NS = 104_167;
    localparam integer BLINK_HALF_CYCLES = 8_000;

    logic clk    = 1'b0;
    logic rst_n  = 1'b0;
    logic rx_pin = 1'b1;
    logic led_out;

    integer cycle_number;
    integer next_toggle;
    integer received_frames;
    logic expected_led;
    logic previous_rx_done;
    logic command_pending;
    logic [7:0] pending_byte;
    logic [7:0] last_received_byte;
    logic last_frame_error;

    uart_led_top #(
        .CLK_HZ(CLK_HZ),
        .BLINK_HALF_CYCLES(BLINK_HALF_CYCLES)
    ) dut (
        .clk(clk), .rst_n(rst_n), .rx_pin(rx_pin), .led_out(led_out)
    );

    always #(CLK_PERIOD_NS / 2) clk = !clk;

    // Kiểm tra ở cạnh xuống, sau khi RTL cập nhật tại cạnh lên.
    // Mô hình dự đoán LED theo mốc chu kỳ và không đọc counter của RTL.
    always @(negedge clk) begin
        if (!rst_n) begin
            cycle_number       = 0;
            next_toggle        = -1;
            received_frames    = 0;
            expected_led       = 1'b0;
            previous_rx_done   = 1'b0;
            command_pending    = 1'b0;
            pending_byte       = '0;
            last_received_byte = '0;
            last_frame_error   = 1'b0;
        end else begin
            cycle_number = cycle_number + 1;

            // Lệnh quan sát ở cạnh xuống trước được xử lý ở cạnh lên kế tiếp.
            if (command_pending) begin
                case (pending_byte)
                    "0": begin
                        expected_led = 1'b0;
                        next_toggle = -1;
                    end
                    "1": begin
                        expected_led = 1'b1;
                        next_toggle = -1;
                    end
                    "2": begin
                        expected_led = 1'b0;
                        next_toggle = cycle_number + BLINK_HALF_CYCLES;
                    end
                    default: begin end
                endcase
            end

            if (cycle_number == next_toggle) begin
                expected_led = !expected_led;
                next_toggle = next_toggle + BLINK_HALF_CYCLES;
            end

            if (dut.rx_done && previous_rx_done)
                $fatal(1, "[FAIL] rx_done kéo dài quá một chu kỳ");

            if (dut.rx_done) begin
                received_frames    = received_frames + 1;
                last_received_byte = dut.rx_data;
                last_frame_error   = dut.frame_err;
            end

            previous_rx_done = dut.rx_done;
            command_pending  = dut.rx_done && !dut.frame_err;
            pending_byte     = dut.rx_data;
        end

        if (led_out !== expected_led)
            $fatal(1, "[FAIL] LED sai tại %0t: thực tế=%b, mong đợi=%b",
                   $time, led_out, expected_led);
    end

    task automatic send_and_check(
        input logic [7:0] payload,
        input bit bad_stop,
        input string test_name
    );
        integer frames_before;

        begin
            // Đổi tín hiệu UART lệch cạnh clock để tránh tranh chấp lúc lấy mẫu.
            @(negedge clk);
            #3;
            frames_before = received_frames;

            rx_pin = 1'b0;
            #(UART_BIT_NS);
            for (int i = 0; i < 8; i = i + 1) begin
                rx_pin = payload[i];
                #(UART_BIT_NS);
            end
            rx_pin = !bad_stop;
            #(UART_BIT_NS);
            rx_pin = 1'b1;

            // Quan sát thêm hai nửa chu kỳ nhấp nháy và phát hiện xung nhận dư.
            repeat (2 * BLINK_HALF_CYCLES) @(negedge clk);
            #1;

            if (received_frames != frames_before + 1)
                $fatal(1, "[FAIL] %s: số frame nhận được khác 1", test_name);

            if ((last_received_byte !== payload) ||
                (last_frame_error !== bad_stop))
                $fatal(1, "[FAIL] %s: sai byte nhận hoặc cờ framing error", test_name);

            $display("[PASS] %s", test_name);
        end
    endtask

    task automatic reset_dut;
        begin
            @(negedge clk);
            #3;
            rst_n = 1'b0;
            repeat (4) @(negedge clk);
            #3;
            rst_n = 1'b1;
            repeat (4) @(negedge clk);
            #1;
            if (led_out !== 1'b0)
                $fatal(1, "[FAIL] LED phải tắt sau reset");
        end
    endtask

    initial begin
        // Ghi tín hiệu cần dùng để trình diễn trên waveform.
        $dumpfile("uart_led.vcd");
        $dumpvars(1, dut);
        $dumpvars(1, dut.u_led);

        reset_dut();
        $display("[PASS] Reset ban đầu đưa LED về OFF");

        send_and_check("1", 1'b0, "Lệnh 1 bật LED liên tục");
        send_and_check("2", 1'b0, "Lệnh 2 nhấp nháy đúng nhịp");
        send_and_check("x", 1'b0, "Ký tự ngoài tập lệnh giữ nguyên nhịp");
        send_and_check("2", 1'b0, "Lệnh 2 lặp lại khởi động lại pha");
        send_and_check("0", 1'b1, "Lệnh 0 có Stop bit sai bị bỏ qua");
        send_and_check("0", 1'b0, "Lệnh 0 hợp lệ tắt LED");
        send_and_check("2", 1'b0, "Vào lại chế độ BLINK trước khi reset");

        wait (led_out === 1'b1);
        reset_dut();
        $display("[PASS] Reset trong pha sáng đưa LED về OFF");

        send_and_check("1", 1'b0, "Hệ thống nhận lệnh bình thường sau reset");
        $display("[PASS] Tất cả ca kiểm thử đã hoàn thành");
        $finish;
    end

    initial begin
        // Dừng mô phỏng nếu một ca kiểm thử bị treo.
        #20_000_000;
        $fatal(1, "[FAIL] Quá thời gian mô phỏng");
    end
endmodule
