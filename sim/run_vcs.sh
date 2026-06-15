#!/bin/bash
# ============================================================================
# tinyriscv VCS Simulation Script
#
# Usage:
#   ./run_vcs.sh                            # run default test (rv32ui-p-add)
#   ./run_vcs.sh ../tests/isa/generated/rv32ui-p-sub.bin  # run specific test
#   ./run_vcs.sh -waves                      # run and open DVE waveform
#   ./run_vcs.sh -regress                    # run all ISA tests
# ============================================================================

set -e

PROJ_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RTL_DIR="${PROJ_ROOT}/rtl"
TB_DIR="${PROJ_ROOT}/tb"
SYN_DIR="${PROJ_ROOT}/syn"
TOOLS_DIR="${PROJ_ROOT}/tools"
SIM_DIR="${PROJ_ROOT}/sim"

TOP_MODULE="tinyriscv_soc_tb"
TEST_BIN="${1:-${PROJ_ROOT}/tests/isa/generated/rv32ui-p-add.bin}"
MEM_FILE="${SIM_DIR}/inst.data"
OUT_VVP="${SIM_DIR}/out.vvp"

# ----------------------------------------------------------------------------
# Step 1: Convert test binary to memory initialization file
# ----------------------------------------------------------------------------
echo "=============================================="
echo " Step 1: Converting bin → mem"
echo "   Input:  $TEST_BIN"
echo "   Output: $MEM_FILE"
echo "=============================================="
python3 "${TOOLS_DIR}/BinToMem_CLI.py" "$TEST_BIN" "$MEM_FILE"

# ----------------------------------------------------------------------------
# Step 2: Compile RTL + Testbench with VCS (3-step flow)
# ----------------------------------------------------------------------------
echo ""
echo "=============================================="
echo " Step 2: VCS Compilation (vlogan + vcs)"
echo "=============================================="

cd "${SIM_DIR}"

# VCS compile — single-step (fast for small designs)
vcs -full64 -sverilog +v2k \
    -timescale=1ns/1ps \
    -debug_access+all \
    +incdir+"${RTL_DIR}/core" \
    +define+OUTPUT="signature.output" \
    -f "${SYN_DIR}/rtl_filelist.f" \
    "${TB_DIR}/tinyriscv_soc_tb.v" \
    -o simv \
    -l vcs_compile.log

if [ $? -ne 0 ]; then
    echo "ERROR: VCS compilation failed. Check vcs_compile.log"
    exit 1
fi

# ----------------------------------------------------------------------------
# Step 3: Run simulation
# ----------------------------------------------------------------------------
echo ""
echo "=============================================="
echo " Step 3: Running Simulation"
echo "=============================================="

./simv -l vcs_run.log

# Check result
if grep -q "TEST_PASS" vcs_run.log; then
    echo ""
    echo "=============================================="
    echo " RESULT: TEST_PASS"
    echo "=============================================="
else
    echo ""
    echo "=============================================="
    echo " RESULT: TEST_FAIL (or not found)"
    echo "=============================================="
    grep -E "TEST_(PASS|FAIL)|fail testnum" vcs_run.log || true
fi

# ----------------------------------------------------------------------------
# Step 4: Open waveform (if -waves flag)
# ----------------------------------------------------------------------------
if [ "$2" == "-waves" ] || [ "$3" == "-waves" ]; then
    echo ""
    echo "=== Opening DVE waveform ==="
    dve -vpd inter.vpd &
fi

echo ""
echo "Logs:  ${SIM_DIR}/vcs_compile.log  ${SIM_DIR}/vcs_run.log"
echo "VCD:   ${SIM_DIR}/tinyriscv_soc_tb.vcd"
