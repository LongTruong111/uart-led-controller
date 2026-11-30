# Điều khiển LED qua UART bằng SystemVerilog

UART RX dùng cấu hình 9.600 baud, 8N1. ASCII `0` tắt LED, `1` bật LED
và `2` khởi động lại chế độ nhấp nháy từ pha tắt. Frame lỗi hoặc ký tự
ngoài tập lệnh giữ nguyên chế độ. Reset đưa LED về OFF.

## Chạy trên Ubuntu hoặc WSL

1. Chạy `bash run_sim.sh` để biên dịch và chạy testbench.
2. Xem kết quả trong `build/simulation.log`.
3. Chạy `bash open_wave.sh` để mở waveform với các tín hiệu demo.

`rtl/` chứa UART RX, bộ điều khiển LED và top-level.
`tb/` chứa testbench. `sim/` chứa danh sách file và cấu hình GTKWave.
Trong testbench, LED đảo mức sau mỗi 8.000 clock, tương đương 160 µs ở 50 MHz.
