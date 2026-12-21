ROOT    := ..
SIM     ?= verilator
PROG    ?= $(ROOT)/sw/tests/isa_test/isa_test.hex
DMEM_W  ?= 16
VCD     ?= 0

# Auto-detect IMEM width and testbench overrides
ifeq ($(findstring isa_test,$(PROG)),isa_test)
    IMEM_W  ?= 26
    GRP_CNT ?= 100
    MAX_CYC ?= 50000000
else ifeq ($(findstring mcu_test,$(PROG)),mcu_test)
    IMEM_W  ?= 16
    GRP_CNT ?= 9
    MAX_CYC ?=
else
    IMEM_W  ?= 16
    GRP_CNT ?=
    MAX_CYC ?=
endif

BUILD   := build
REPORT  ?= $(BUILD)/test_report.txt

CROSS   ?= riscv64-unknown-elf-
CC      := $(CROSS)gcc
OBJCOPY := $(CROSS)objcopy
CFLAGS  := -march=rv32i -mabi=ilp32 -nostdlib -ffreestanding -O2 -I $(ROOT)/sw/common
LDFLAGS ?= -T $(ROOT)/sw/linker/link.ld

# Chỉ lấy file trong rtl/core và rtl/top/rv32i_pipeline.sv (loại trừ de10_wrapper.sv)
RTL     := $(wildcard $(ROOT)/rtl/core/*.sv $(ROOT)/rtl/core/*/*.sv) $(ROOT)/rtl/top/rv32i_pipeline.sv
TB      := tb/tb_device.sv tb/tb_top.sv
INC     := +incdir+tb
SRCS    := $(RTL) $(TB)

ISA_HEX := $(sort $(wildcard $(ROOT)/sw/tests/isa_test/*.hex))
C_HEX   := $(sort $(filter-out %_4b.hex,$(wildcard $(ROOT)/sw/tests/c_tests/*/build/*.hex)))

DEFS := +define+PROGRAMFILE=\"$(PROG)\" \
        +define+IMEM_ADDR_WIDTH=$(IMEM_W) \
        +define+DMEM_ADDR_WIDTH=$(DMEM_W) \
        +define+REPORT_FILE=\"$(REPORT)\"

ifeq ($(VCD),1)
DEFS += +define+DUMP_VCD
endif
ifneq ($(MAX_CYC),)
DEFS += +define+MAX_CYCLES=$(MAX_CYC)
endif
ifneq ($(GRP_CNT),)
DEFS += +define+GROUP_COUNT=$(GRP_CNT)
endif

.PHONY: sim verilator iverilog mcu isa c-tests all clean

sim: $(SIM)

verilator:
	@mkdir -p $(BUILD)
	@echo "Compiling $(PROG) ..."
	@verilator --binary --timing -j 0 \
		-Wno-fatal -Wno-TIMESCALEMOD -Wno-WIDTHEXPAND -Wno-UNOPTFLAT \
		--top-module tb_top \
		-Mdir $(BUILD)/obj_dir \
		$(INC) $(DEFS) $(SRCS) > $(BUILD)/compile.log 2>&1 \
		|| { cat $(BUILD)/compile.log; exit 1; }
	@./$(BUILD)/obj_dir/Vtb_top
	@if [ "$(VCD)" = "1" ] && [ -f wave.vcd ]; then mv -f wave.vcd $(BUILD)/wave.vcd; fi

iverilog:
	@mkdir -p $(BUILD)
	iverilog -g2012 -s tb_top $(INC) $(DEFS) -o $(BUILD)/sim.vvp $(SRCS)
	vvp $(BUILD)/sim.vvp
	@if [ "$(VCD)" = "1" ] && [ -f wave.vcd ]; then mv -f wave.vcd $(BUILD)/wave.vcd; fi

mcu:
	@$(MAKE) --no-print-directory sim SIM=$(SIM) PROG=$(ROOT)/sw/tests/c_tests/mcu_test/build/mcu_test.hex

isa:
	@for f in $(ISA_HEX); do \
		echo "=== $$f ==="; \
		$(MAKE) --no-print-directory sim SIM=$(SIM) PROG="$$f" || exit 1; \
	done

c-tests:
	@for f in $(C_HEX); do \
		echo "=== $$f ==="; \
		$(MAKE) --no-print-directory sim SIM=$(SIM) PROG="$$f" || exit 1; \
	done

all: isa c-tests

clean:
	rm -rf $(BUILD) wave.vcd