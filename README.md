<div align="center">

# RV32I Core: RTL Design, Verification & Performance Benchmark Suite

**A 32-bit 5-stage pipelined RISC-V processor core with G-share branch prediction, verified in RTL simulation and deployed on Intel Cyclone V FPGA.**

![Language](https://img.shields.io/badge/Language-SystemVerilog%20%7C%20C%20%7C%20RISC--V%20Asm-007ACC?style=flat-square)
![ISA](https://img.shields.io/badge/ISA-RV32I-2E8B57?style=flat-square)
![FPGA](https://img.shields.io/badge/FPGA-DE10--Standard%20%28Cyclone%20V%29-E05D44?style=flat-square)
![Verification](https://img.shields.io/badge/Tests-100%2F100%20ISA%20%7C%209%2F9%20MCU-brightgreen?style=flat-square)
![License](https://img.shields.io/badge/License-MIT-lightgrey?style=flat-square)

[Overview](#1-overview) • [Hardware Spec](#2-key-features--hardware-specification) • [Structure](#3-repository-structure) • [Benchmarks](#4-verification--performance-benchmarks) • [FPGA Results](#5-fpga-synthesis--timing-results) • [Getting Started](#7-getting-started)

</div>

---

## 1. Overview

This repository presents the design, RTL implementation, FPGA deployment, and comprehensive verification environment for a 32-bit 5-stage pipelined processor core compliant with the **RISC-V Base Integer Instruction Set (RV32I)**.

To quantify microarchitectural trade-offs, the design supports multiple configurable hazard-handling and branch-prediction schemes—ranging from a baseline **Stall-only** pipeline to full **Data Forwarding** with **Static**, **Bimodal**, and **G-share (BTB + PHT + GHR)** dynamic branch prediction. The core passes **100/100 ISA compliance tests** and **9/9 MCU tests**, and is synthesized onto the **Terasic DE10-Standard (Intel Cyclone V `5CSXFC6D6F31C6`)** FPGA running bare-metal applications.

## 2. Key Features & Hardware Specification

* **ISA Compliance:** Full support for the 32-bit **RV32I** base integer instruction set (37 core instructions).
* **Microarchitecture:** Classic 5-stage pipelined processor (`IF` – `ID` – `EX` – `MEM` – `WB`).
* **Data Path & Memory:**
  * 32-bit data bus and register width; 32-bit byte-addressable address space (Little-Endian).
  * 32 general-purpose 32-bit registers (`x0`–`x31`), with `x0` hardwired to `0`.
  * Memory map: `IMEM` at `0x8000_0000` (16 KiB), `DMEM` at `0x8400_0000` (16 KiB), and memory-mapped I/O (`LED`, `HEX`, `SW`, `KEY`, `TIMER`, `GPIO`) starting at `0x4000_0000`.
* **Hazard Handling Unit:**
  * **Data Hazards:** Resolved via dedicated **Forwarding/Bypassing** paths from `EX/MEM` and `MEM/WB` stages to ALU inputs, paired with automatic **Stall (Bubble)** insertion for Load-Use hazards.
  * **Control Hazards:** Configurable dynamic branch prediction using a **256-entry BTB**, **2-bit saturating counter PHT** (256/1024 entries), and **Global History Register (GHR)** with pipeline **Flush** and priority-1 PC redirect upon misprediction.

### Gshare Branch Predictor & BTB Microarchitecture

<p align="center">
  <img src="docs/gshare_branch_predictor_arch.png" alt="Gshare Branch Predictor & BTB Microarchitecture" width="90%">
  <br>
  <em>Figure 1: Synchronous IF-stage lookup (BTB + XOR-indexed PHT/GHR) and EX-stage branch resolution, misprediction recovery, and predictor update loop (<code>bru.sv</code>, <code>btb.sv</code>, <code>gshare.sv</code>, <code>hazard_unit.sv</code>).</em>
</p>

### Core Modules

| Stage | Module(s) | Description |
| :--- | :--- | :--- |
| **IF** | `pc_unit.sv`, `btb.sv`, `gshare.sv` | 32-bit Program Counter, synchronous BTB/PHT lookup, and Instruction Memory (`I-MEM`) interface. |
| **ID** | `controller_unit.sv`, `regfile.sv`, `immgen_unit.sv` | Instruction decoder, 32x32-bit Register File, and sign-extending Immediate Generator (I, S, B, U, J formats). |
| **EX** | `alu32_bit.sv`, `brc_unit.sv`, `bru.sv`, `forwarding_unit.sv` | 32-bit ALU, branch comparator, branch resolution & predictor update unit, and EX forwarding logic. |
| **MEM** | `lsu.sv`, `load_unit.sv`, `store_unit.sv` | Load/Store Unit supporting Byte (`LB`/`LBU`/`SB`), Half-word (`LH`/`LHU`/`SH`), and Word (`LW`/`SW`) transfers via `simple_bus.sv`. |
| **WB** | `pipelined.sv` | Write-back mux selecting ALU output, memory read data, or `PC + 4` (for `JAL`/`JALR`). |

## 3. Repository Structure

```text
.
├── docs/                                   # Architecture diagrams & reports
│   └── gshare_branch_predictor_arch.png
├── rtl/                                    # SystemVerilog hardware source files
│   ├── core/                               # 5-stage RV32I core & internal subsystems
│   │   ├── bus/                            # System bus (address_decoder, bus_read_mux, simple_bus)
│   │   ├── mem/                            # Instruction & data memory (imem, dmem)
│   │   ├── periph/                         # Peripherals (GPIO, HEX, LED, SW/KEY, Timer, 64-bit Counter)
│   │   ├── predictor/                      # Branch predictors (bht, btb, gshare)
│   │   └── *.sv                            # Datapath, ALU, RegFile, BRU, LSU, Hazard & Forwarding units
│   └── top/                                # Top-level integration & FPGA wrapper
│       ├── rv32i_pipeline.sv               # SoC top-level (core + bus + memory + peripherals)
│       └── de10_wrapper.sv                 # Terasic DE10-Standard board wrapper (clock, POR, debounce, GPIO)
├── sim/                                    # RTL simulation & verification environment
│   ├── Makefile                            # Build & regression runner (Verilator / Icarus Verilog)
│   └── tb/                                 # Self-checking testbench (tb_top.sv, tb_device.sv, headers)
├── sw/                                     # Verification suites & bare-metal applications
│   ├── apps/                               # FPGA demo apps (app_sum_to_n.s, app_bit_counter.s, app_calc.s)
│   ├── common/                             # Shared C runtime & headers (mcu.h, custom_printf, io_test.h)
│   ├── linker/                             # Linker script (link.ld)
│   └── tests/                              # Regression test suites
│       ├── isa_test/                       # RV32I ISA compliance test (isa_test.hex.gz)
│       └── c_tests/                        # C peripheral & MCU tests (gpio, hex, reg, sw_led, timer, mcu_test)
└── README.md                               # Project documentation
```

## 4. Verification & Performance Benchmarks

Performance efficiency is evaluated using standard architectural formulas extracted from RTL simulation logs:

$$
\text{CPI} = \frac{\text{Total Cycles}}{\text{Total Instructions}}, \qquad \text{IPC} = \frac{1}{\text{CPI}} = \frac{\text{Total Instructions}}{\text{Total Cycles}}
$$

### Configuration Comparison

| Configuration | ISA_TEST | MCU_TEST | IPC | Mispredictions | Accuracy (%) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **1. Stall only** | 100/100 | 9/9 | 0.3667 | 352,244 | 10.37 |
| **2. Forwarding** | 100/100 | 9/9 | 0.7523 | 352,136 | 10.35 |
| **3. Static, taken** | 100/100 | 9/9 | 0.9528 | 49,381 | 87.43 |
| **4. Bimodal** | 100/100 | 9/9 | 0.9681 | 31,453 | 91.99 |
| **5. G-share** | 100/100 | 9/9 | **0.9701** | **29,166** | **92.57** |

## 5. FPGA Synthesis & Timing Results

The highest-performing configuration (**Configuration 5: G-share with stall and forwarding**) was synthesized and verified on the **Terasic DE10-Standard** (`Cyclone V 5CSXFC6D6F31C6`) board.

| Item | Result |
| :--- | :--- |
| **Configuration Used** | G-share (stall and forwarding) |
| **Board Clock / MCU Clock (MHz)** | 50 / 25 (`CLOCK_50` divided by 2) |
| **Worst Setup Slack / Worst Hold Slack (ns)** | 10.934 / 0.172 (`mcu_clk`, worst over all corners) |
| **Maximum Frequency, $F_{\max}$ (MHz)** | 34.40 (`mcu_clk`, Slow 1100mV 0C model) |
| **IPC (`MCU_TEST`) / IPS (MIPS)** | 0.9701 / 33.37 at $F_{\max}$ (24.25 at the 25 MHz board clock) |
| **Logic Elements / ALMs (used / available)** | 2,556 / 41,910 ALMs (6%) |
| **Registers** | 3,211 (~1.9% of 167,640) |
| **Memory Bits (used / available)** | 317,440 / 5,662,720 bits (6%), 39 / 553 RAM blocks |

## 6. Onboard FPGA Applications

| Application | Input Used | Output Used | FPGA Board |
| :--- | :--- | :--- | :--- |
| **Sum to N** | `SW[9:0]`: unsigned $N$ (0–1023). `KEY0` latches $N$, `KEY2` calculates, `KEY3` clears. | `HEX5`–`HEX0`: decimal sum $1 + \dots + N$ (up to 523,776). `LEDR[9:0]`: low bits of the sum. Shows `"Err"` if `KEY2` is pressed before $N$ is latched. | DE10-Standard (Cyclone V `5CSXFC6D6F31C6`) |
| **Bit Counter** | `SW[9:0]`: unsigned input (0–1023). `KEY0` latches, `KEY2` counts, `KEY3` clears. | `HEX1`:`HEX0`: number of set bits (0–10). `HEX2`: index of highest set bit (0–9), `"-"` for input 0. `LEDR[9:0]`: latched input. Shows `"Err"` if `KEY2` is pressed before latching. | DE10-Standard (Cyclone V `5CSXFC6D6F31C6`) |
| **Full Calculator** | `SW[7:0]`: signed operand (-128 to 127). `SW[9:8]`: operation (`00` add, `01` sub, `10` mul, `11` div). `KEY0` captures A, `KEY1` captures B, `KEY2` calculates, `KEY3` clears. | `HEX4`–`HEX0`: decimal result, `HEX5`: minus sign when negative. `LEDR[9:0]`: low bits of the result. Shows `"Err"` on division by zero. | DE10-Standard (Cyclone V `5CSXFC6D6F31C6`) |

## 7. Getting Started

### Prerequisites

* **RTL Simulator:** Verilator (default) or Icarus Verilog (`iverilog`)
* **Cross-Compiler:** `riscv64-unknown-elf-gcc` (RISC-V GNU Toolchain with `-march=rv32i -mabi=ilp32`)
* **Synthesis Tool:** Intel Quartus Prime (for DE10-Standard FPGA deployment)
* **Build Tools:** `make`, `python3`

### Running Verification & Benchmarks

All simulation commands are executed from the `sim/` directory:

```bash
# Decompress the ISA compliance hex file before running `make isa` or `make all`
gunzip -k sw/tests/isa_test/isa_test.hex.gz

cd sim/

# Run the MCU integration & benchmark suite (defaults to Verilator)
make mcu

# Run the RV32I ISA compliance suite (100/100 tests)
make isa

# Run all C peripheral tests
make c-tests

# Run the full regression suite (ISA + C tests)
make all

# Optional: switch simulator or dump waveform (build/wave.vcd)
make mcu SIM=iverilog
make mcu VCD=1

# Clean build artifacts
make clean
```

## 8. Roadmap & Future Improvements

- [x] Implement forwarding, static branch prediction, Bimodal, and G-share (BTB + PHT + GHR) predictors.
- [x] Synthesize and deploy bare-metal applications on Intel Cyclone V (`DE10-Standard`).
- [ ] Implement the **M-Extension (RV32IM)** for hardware multiplication and division.
- [ ] Add automated CI/CD regression testing via GitHub Actions.

## 9. License

This project is licensed under the MIT License. See the `LICENSE` file for details.