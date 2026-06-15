# ============================================================================
# tinyriscv Simulation Makefile
#
# Targets:
#   make iverilog   — Compile & run with iverilog (open-source)
#   make vcs        — Compile & run with VCS (Synopsys)
#   make wave       — Open waveform with gtkwave (iverilog) or dve/verdi (VCS)
#   make clean      — Remove generated files
#
# Environment variables (override on command line):
#   TEST_BIN  — Path to test binary (.bin)
#               Default: ../tests/isa/generated/rv32ui-p-add.bin
#   VCS_OPTS   — Extra VCS compile options
#   SIMV_OPTS  — Extra simv runtime options
# ============================================================================

PROJ_ROOT  ?= ..
RTL_DIR    ?= $(PROJ_ROOT)/rtl
TB_DIR     ?= $(PROJ_ROOT)/tb
TOOLS_DIR  ?= $(PROJ_ROOT)/tools
SYN_DIR    ?= $(PROJ_ROOT)/syn

# Test binary selection
TEST_BIN   ?= ../tests/isa/generated/rv32ui-p-add.bin
MEM_FILE   ?= inst.data

# Design top-level
TOP        ?= tinyriscv_soc_tb

# ============================================================================
# Common settings
# ============================================================================
IVERILOG   ?= iverilog
VVP        ?= vvp
VCS        ?= vcs
SIMV       ?= ./simv

# iverilog options
IV_OPTS     = -I $(RTL_DIR)/core \
              -D 'OUTPUT="signature.output"' \
              -o out.vvp

IV_FILES    = $(TB_DIR)/tinyriscv_soc_tb.v

# VCS options (use 3-step flow: vlogan → vhdlan → vcs, or single-step)
# Single-step VCS flow
VCS_OPTS   += -full64 -sverilog +v2k -timescale=1ns/1ps \
              -debug_access+all \
              +incdir+$(RTL_DIR)/core \
              +define+OUTPUT="signature.output" \
              -o simv

VCS_FILES   = $(TB_DIR)/tinyriscv_soc_tb.v

# ============================================================================
# iverilog flow
# ============================================================================
.PHONY: iverilog
iverilog: $(MEM_FILE)
	@echo "=== Compiling RTL with iverilog ==="
	$(IVERILOG) $(IV_OPTS) -f $(SYN_DIR)/rtl_filelist.f $(IV_FILES)
	@echo "=== Running simulation ==="
	$(VVP) out.vvp

.PHONY: iverilog_compile
iverilog_compile:
	@echo "=== Compiling RTL with iverilog ==="
	$(IVERILOG) $(IV_OPTS) -f $(SYN_DIR)/rtl_filelist.f $(IV_FILES)

.PHONY: iverilog_run
iverilog_run: $(MEM_FILE)
	@echo "=== Running iverilog simulation ==="
	$(VVP) out.vvp

# ============================================================================
# VCS flow
# ============================================================================
.PHONY: vcs
vcs: $(MEM_FILE) vcs_compile
	@echo "=== Running VCS simulation ==="
	$(SIMV) $(SIMV_OPTS) -l vcs_run.log

.PHONY: vcs_compile
vcs_compile:
	@echo "=== Compiling RTL with VCS ==="
	$(VCS) $(VCS_OPTS) -f $(SYN_DIR)/rtl_filelist.f $(VCS_FILES) -l vcs_compile.log

.PHONY: vcs_run
vcs_run: $(MEM_FILE)
	@echo "=== Running VCS simulation ==="
	$(SIMV) $(SIMV_OPTS) -l vcs_run.log

# VCS 3-step flow (recommended for large designs)
.PHONY: vcs_3step
vcs_3step: $(MEM_FILE)
	@echo "=== VCS 3-step flow ==="
	vlogan -full64 -sverilog +v2k +incdir+$(RTL_DIR)/core \
		+define+OUTPUT="signature.output" \
		-f $(SYN_DIR)/rtl_filelist.f $(VCS_FILES) -l vlogan.log
	vcs -full64 $(TOP) -debug_access+all -o simv -l vcs.log
	@echo "=== Running simulation ==="
	$(SIMV) $(SIMV_OPTS) -l simv.log

# ============================================================================
# Waveform viewing
# ============================================================================
.PHONY: wave
wave:
	@if [ -f tinyriscv_soc_tb.vcd ]; then \
		echo "=== Opening waveform with gtkwave ==="; \
		gtkwave tinyriscv_soc_tb.vcd & \
	else \
		echo "No VCD file found. Run 'make iverilog' or 'make vcs' first."; \
	fi

.PHONY: wave_dve
wave_dve:
	@if [ -f inter.vpd ]; then \
		dve -vpd inter.vpd & \
	else \
		echo "No VPD file found. Rebuild VCS with -debug_access+all."; \
	fi

.PHONY: wave_verdi
wave_verdi:
	@if [ -f novas.fsdb ]; then \
		verdi -ssf novas.fsdb & \
	else \
		echo "No FSDB file found. Add \$fsdbDumpfile to testbench and rerun."; \
	fi

# ============================================================================
# Memory file generation (bin → verilog mem format)
# ============================================================================
$(MEM_FILE): $(TEST_BIN)
	@echo "=== Converting $(TEST_BIN) → $(MEM_FILE) ==="
	python3 $(TOOLS_DIR)/BinToMem_CLI.py $(TEST_BIN) $(MEM_FILE)

.PHONY: mem
mem:
	@echo "=== Generating memory file ==="
	python3 $(TOOLS_DIR)/BinToMem_CLI.py $(TEST_BIN) $(MEM_FILE)

# ============================================================================
# Regression (all ISA tests)
# ============================================================================
.PHONY: regress
regress:
	python3 test_all_isa.py

# ============================================================================
# Cleanup
# ============================================================================
.PHONY: clean
clean:
	rm -f out.vvp simv
	rm -f inst.data
	rm -f tinyriscv_soc_tb.vcd
	rm -f *.log *.vpd *.fsdb
	rm -rf simv.daidir
	rm -rf csrc
	rm -rf DVEfiles
	rm -rf ucli.key
	rm -f vc_hdrs.h
	rm -f *.vcd

.PHONY: distclean
distclean: clean
	rm -rf novas.* verdiLog
	rm -rf stack.info.*
