# Design and Verification of a UART-Based LED Controller

This personal SystemVerilog project receives ASCII commands over UART and controls an LED in three modes: OFF, ON, and BLINK. A self-checking testbench drives serial frames and checks both receive results and LED timing. The project report records **10/10 directed cases passing** with Icarus Verilog 12.0 in RTL simulation.

## Quick start

On Ubuntu or Windows Subsystem for Linux (WSL) with Ubuntu, install Icarus Verilog and run the testbench:

```bash
sudo apt update
sudo apt install iverilog

git clone https://github.com/LongTruong111/uart-led-controller.git
cd uart-led-controller
bash run_sim.sh
```

The script writes the test log to `build/simulation.log` and the VCD trace to `build/uart_led.vcd`. On a system with GUI support, install GTKWave and run `bash open_wave.sh` to load the demo signals.

## RTL design

```mermaid
flowchart LR
    RX["rx_pin"] --> Receiver["UART RX"]
    Receiver -->|"rx_done, frame_err"| Gate["Frame validation"]
    Receiver -->|"rx_data"| Control["LED controller"]
    Gate -->|"byte_valid"| Control
    Control --> LED["led_out"]
```

| Item | Specification |
| --- | --- |
| System clock | 50 MHz by default |
| UART input | 9,600 baud, 8N1, LSB first |
| RX sampling | Two-flip-flop synchronizer, midpoint Start-bit check, one sample per data bit and Stop bit |
| Reset | Active-low asynchronous reset, LED returns to OFF |
| Default blink timing | 500 ms per half-period at 50 MHz, yielding a 1 Hz blink |
| Testbench blink timing | 8,000 clock cycles per half-period, or 160 µs at 50 MHz |

| ASCII | Hex | LED behavior |
| --- | --- | --- |
| `0` | `0x30` | Turn off |
| `1` | `0x31` | Turn on continuously |
| `2` | `0x32` | Start or restart blinking from the OFF phase |

- [`uart_rx.sv`](rtl/uart_rx.sv) reconstructs the byte and pulses `rx_done` for one clock cycle. A low Stop-bit sample raises `frame_err` and makes the receiver wait for the line to return high.
- [`uart_led_top.sv`](rtl/uart_led_top.sv) forwards the byte as valid only when `rx_done && !frame_err`.
- [`led_controller.sv`](rtl/led_controller.sv) decodes the command and applies it on the next rising edge after receive completion. Unsupported bytes and frames with a framing error leave the current LED mode and blink schedule intact.

## Verification

[`tb_uart_led.sv`](tb/tb_uart_led.sv) drives directed 8N1 frames and checks the received byte, framing-error flag, and completion count against the stimulus. A monitor checks for consecutive sampled cycles with `rx_done` asserted. A cycle-based LED reference model uses the observed receive event to predict the output on each falling clock edge without reading the DUT blink counter.

| Scenario | Expected behavior |
| --- | --- |
| Startup reset, reset during the ON phase of BLINK, and a new command after reset | LED returns to OFF and the receiver accepts commands after reset |
| Valid `1` and `0` | LED turns on continuously or turns off |
| Valid `2` from ON or OFF, and a repeated `2` while blinking | BLINK starts or restarts from OFF, with a toggle every 8,000 cycles |
| Unsupported `x` while blinking | Blink schedule continues |
| `0` with an invalid Stop bit while blinking | `frame_err` is asserted and the blink schedule continues |

### Waveform evidence

![Two simulated LED output traces. With a low Stop bit, the LED continues to blink every 160 microseconds. With a valid Stop bit, the LED stays off after the command.](docs/images/uart-stop-bit-comparison.png)

Both frames carry ASCII `0` (`0x30`). In the recorded VCD, the low Stop bit leaves the adjacent LED transitions 160 µs apart. The valid Stop bit turns the LED off one 20 ns clock period after `rx_done` rises. The 20 ns offset is below the figure's displayed resolution.

### Verification scope

The reported result covers a directed RTL simulation at nominal baud and one stimulus phase alignment. The current suite uses a shortened blink interval. It leaves baud mismatch, phase sweeps, back-to-back frames, and reset during a UART frame uncharacterized. FPGA deployment has not been performed.

## References

1. [Microchip Technology, DS40002576B, §25.3.2.1, Frame Formats](https://onlinedocs.microchip.com/oxy/GUID-C431CD9B-65A0-4015-871C-58A444612066-en-US-3/GUID-F84E04E8-3235-4E21-89A9-D1911E9B91DD.html)
2. [IEEE Std 1800-2023, IEEE Standard for SystemVerilog](https://standards.ieee.org/ieee/1800/7743/), §§4.4, 9.2.2, and 10.4.2
3. [Intel, Quartus Prime Pro Edition User Guide: Design Recommendations, document 683082](https://www.intel.com/programmable/technical-pdfs/683082.pdf), chapter 3, Managing Metastability
4. [Icarus Verilog, iverilog Command Line Flags](https://steveicarus.github.io/iverilog/usage/command_line_flags.html)

Related project: [Design and Verification of a Full-Duplex UART Controller](https://github.com/LongTruong111/uart-controller-systemverilog)

## Author

**Long Truong**  
Vietnam-Korea University of Information and Communication Technology (VKU), The University of Danang
