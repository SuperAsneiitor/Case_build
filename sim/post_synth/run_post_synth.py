#!/usr/bin/env python3
"""
============================================================================
tinyriscv Post-Synthesis Simulation Flow
============================================================================

Flow:
  Step 1: Yosys synthesis          RTL → gate-level netlist
  Step 2: iverilog compilation     netlist + tb → out_post.vvp
  Step 3: vvp simulation           run gate-level sim
  Step 4: result check             compare with pre-synthesis baseline

Usage:
  # First time (or after RTL changes): full flow
  python3 run_post_synth.py --synth

  # Skip synthesis (reuse existing netlist):
  python3 run_post_synth.py

  # Specify a different test program:
  python3 run_post_synth.py --synth --bin ../inst.data

  # Clean outputs:
  python3 run_post_synth.py --clean

Prerequisites:
  yosys  >= 0.30   (sudo apt install yosys)
  iverilog >= 12.0 (sudo apt install iverilog)
"""

import sys
import os
import subprocess
import argparse
import shutil
import time


# ==============================================================================
# Configuration
# ==============================================================================
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJ_ROOT  = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))

# File paths
YOSYS_SCRIPT    = os.path.join(SCRIPT_DIR, "yosys_synth.ys")
TB_FILE         = os.path.join(SCRIPT_DIR, "tb_post_synth.v")
NETLIST_FILE    = os.path.join(SCRIPT_DIR, "post_synth_netlist.v")
VVP_OUT         = os.path.join(SCRIPT_DIR, "out_post.vvp")
VCD_FILE        = os.path.join(SCRIPT_DIR, "tinyriscv_soc_tb_post_synth.vcd")
INST_DATA       = os.path.join(SCRIPT_DIR, "..", "inst.data")
YOSYS_OUT_LOG   = os.path.join(SCRIPT_DIR, "yosys_synth.log")
IVERILOG_LOG    = os.path.join(SCRIPT_DIR, "iverilog_post.log")
VVP_LOG         = os.path.join(SCRIPT_DIR, "vvp_post.log")

# Pre-synthesis baseline VVP (for comparison)
PRE_SYNTH_VVP   = os.path.join(SCRIPT_DIR, "..", "out.vvp")

# Tools
YOSYS_EXE    = shutil.which("yosys")
IVERILOG_EXE = shutil.which("iverilog")
VVP_EXE      = shutil.which("vvp")

# Yosys cell simulation library paths (search order)
YOSYS_CELL_DIRS = [
    "/usr/share/yosys",
    "/usr/local/share/yosys",
    "/usr/share/yosys/simlib",
    os.path.expanduser("~/.local/share/yosys"),
]


# ==============================================================================
# Helper Functions
# ==============================================================================
def find_yosys_cells():
    """Find the yosys cell simulation library (with fallback)."""
    # First, check for yosys system cell library
    candidates = [
        "simcells.v",
        "simlib.v",
        "cmos_cells.v",
    ]
    for d in YOSYS_CELL_DIRS:
        for c in candidates:
            p = os.path.join(d, c)
            if os.path.isfile(p):
                return p

    # Fallback: use our minimal cell library
    fallback = os.path.join(SCRIPT_DIR, "ys_cells.v")
    if os.path.isfile(fallback):
        print("  [INFO] Using fallback cell library: ys_cells.v")
        return fallback

    return None


def run_cmd(cmd, log_file=None, timeout=300):
    """Run a command, capture output to log file and print."""
    print(f"  [CMD] {' '.join(cmd)}")
    with open(log_file, "w") if log_file else open(os.devnull, "w") as f:
        proc = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT)
        try:
            proc.wait(timeout=timeout)
            return proc.returncode
        except subprocess.TimeoutExpired:
            proc.kill()
            print(f"  [ERROR] Timeout after {timeout}s")
            return -1


def check_tools():
    """Verify all required tools are available."""
    missing = []
    if not YOSYS_EXE:
        missing.append("yosys   (sudo apt install yosys)")
    if not IVERILOG_EXE:
        missing.append("iverilog (sudo apt install iverilog)")
    if not VVP_EXE:
        missing.append("vvp     (sudo apt install iverilog)")

    if missing:
        print("[ERROR] Missing tools:")
        for m in missing:
            print(f"  - {m}")
        return False

    print(f"  yosys    : {YOSYS_EXE}")
    print(f"  iverilog : {IVERILOG_EXE}")
    print(f"  vvp      : {VVP_EXE}")
    return True


# ==============================================================================
# Step 1: Synthesis
# ==============================================================================
def step_synth():
    """Run yosys to synthesize RTL into gate-level netlist."""
    print("\n" + "=" * 60)
    print("  Step 1/4: Yosys Synthesis (RTL → Gate-Level Netlist)")
    print("=" * 60)

    if not os.path.isfile(YOSYS_SCRIPT):
        print(f"  [ERROR] Synthesis script not found: {YOSYS_SCRIPT}")
        return False

    # Clean previous outputs
    for f in [NETLIST_FILE, YOSYS_OUT_LOG]:
        if os.path.isfile(f):
            os.remove(f)

    cwd = os.getcwd()
    os.chdir(SCRIPT_DIR)
    ret = run_cmd([YOSYS_EXE, YOSYS_SCRIPT], log_file=YOSYS_OUT_LOG, timeout=600)
    os.chdir(cwd)

    if ret != 0 or not os.path.isfile(NETLIST_FILE):
        print(f"  [ERROR] Synthesis failed. See {YOSYS_OUT_LOG}")
        return False

    netlist_size = os.path.getsize(NETLIST_FILE)
    print(f"  [OK] Netlist generated: {NETLIST_FILE} ({netlist_size:,} bytes)")
    return True


# ==============================================================================
# Step 2: iverilog Compilation
# ==============================================================================
def step_compile():
    """Compile gate-level netlist + testbench with iverilog."""
    print("\n" + "=" * 60)
    print("  Step 2/4: iverilog Compilation (Netlist + Testbench)")
    print("=" * 60)

    if not os.path.isfile(NETLIST_FILE):
        print(f"  [ERROR] Netlist not found: {NETLIST_FILE}")
        print(f"  Run with --synth first, or check synthesis output.")
        return False

    # Remove old VVP
    if os.path.isfile(VVP_OUT):
        os.remove(VVP_OUT)

    cmd = [IVERILOG_EXE]
    cmd += ["-o", VVP_OUT]
    cmd += ["-I", os.path.join(PROJ_ROOT, "rtl", "core")]  # for `include "defines.v"
    cmd += ["-D", 'OUTPUT="signature.output"']
    # Suppress common gate-level warnings
    cmd += ["-Wno-timescale"]

    # Add yosys cell simulation library if found
    cell_lib = find_yosys_cells()
    if cell_lib:
        cmd.append(cell_lib)
        print(f"  Cell library: {cell_lib}")
    else:
        print("  [WARN] No yosys cell sim library found.")
        print("  Will continue without explicit cell models (may fail).")
        print("  Run: locate simcells.v or yosys -p 'proc' to find cells.")

    # Post-synthesis testbench (uses top-level ports, not hierarchical refs)
    cmd.append(TB_FILE)

    # Gate-level netlist
    cmd.append(NETLIST_FILE)

    ret = run_cmd(cmd, log_file=IVERILOG_LOG, timeout=120)
    if ret != 0 or not os.path.isfile(VVP_OUT):
        print(f"  [ERROR] Compilation failed. See {IVERILOG_LOG}")
        # Show last few lines of the log
        if os.path.isfile(IVERILOG_LOG):
            with open(IVERILOG_LOG) as f:
                lines = f.readlines()
            for line in lines[-20:]:
                print(f"    {line.rstrip()}")
        return False

    vvp_size = os.path.getsize(VVP_OUT)
    print(f"  [OK] VVP compiled: {VVP_OUT} ({vvp_size:,} bytes)")
    return True


# ==============================================================================
# Step 3: Simulation
# ==============================================================================
def step_simulate():
    """Run vvp gate-level simulation."""
    print("\n" + "=" * 60)
    print("  Step 3/4: vvp Gate-Level Simulation")
    print("=" * 60)

    if not os.path.isfile(VVP_OUT):
        print(f"  [ERROR] VVP not found: {VVP_OUT}")
        return False

    # Copy inst.data to current dir if it exists
    if os.path.isfile(INST_DATA) and not os.path.isfile(
            os.path.join(SCRIPT_DIR, "../inst.data")):
        # inst.data is read by $readmemh with relative path "../inst.data"
        pass

    cwd = os.getcwd()
    os.chdir(SCRIPT_DIR)
    ret = run_cmd([VVP_EXE, VVP_OUT], log_file=VVP_LOG, timeout=60)
    os.chdir(cwd)

    if ret != 0:
        print(f"  [WARN] vvp exited with code {ret}. See {VVP_LOG}")

    # Check VVP log for TEST_PASS / TEST_FAIL
    if os.path.isfile(VVP_LOG):
        with open(VVP_LOG) as f:
            log_text = f.read()
        if "TEST_PASS" in log_text:
            print("  [OK] Gate-Level Simulation: TEST_PASS")
            return True
        elif "TEST_FAIL" in log_text:
            print("  [FAIL] Gate-Level Simulation: TEST_FAIL")
            return False
        else:
            print("  [WARN] Could not determine test result from log")
            return False
    else:
        print("  [WARN] No VVP log generated")
        return False


# ==============================================================================
# Step 4: Result Comparison
# ==============================================================================
def step_compare():
    """Compare post-synthesis result with pre-synthesis baseline."""
    print("\n" + "=" * 60)
    print("  Step 4/4: Compare Pre-Synth vs Post-Synth Results")
    print("=" * 60)

    pre_vvp_log = os.path.join(SCRIPT_DIR, "..", "vvp_pre.log")

    # Check if pre-synthesis VVP log exists
    if not os.path.isfile(pre_vvp_log):
        print("  [INFO] No pre-synthesis log found.")
        print("  Run pre-synthesis simulation first for comparison:")
        print("    cd sim && python3 sim_default_nowave.py")
        # Run pre-synthesis sim for comparison
        print("  Running pre-synthesis simulation now...")
        cwd = os.getcwd()
        os.chdir(os.path.join(SCRIPT_DIR, ".."))
        pre_cmd = [VVP_EXE, PRE_SYNTH_VVP]
        with open("vvp_pre.log", "w") as f:
            proc = subprocess.Popen(pre_cmd, stdout=f, stderr=subprocess.STDOUT)
            try:
                proc.wait(timeout=30)
            except subprocess.TimeoutExpired:
                proc.kill()
        os.chdir(cwd)
        pre_vvp_log = os.path.join(SCRIPT_DIR, "..", "vvp_pre.log")

    if os.path.isfile(pre_vvp_log) and os.path.isfile(VVP_LOG):
        with open(pre_vvp_log) as f:
            pre_text = f.read()
        with open(VVP_LOG) as f:
            post_text = f.read()

        pre_pass  = "TEST_PASS" in pre_text
        post_pass = "TEST_PASS" in post_text

        print(f"  Pre-synthesis  : {'TEST_PASS' if pre_pass else 'TEST_FAIL'}")
        print(f"  Post-synthesis : {'TEST_PASS' if post_pass else 'TEST_FAIL'}")

        if pre_pass == post_pass:
            print("  [OK] Pre- and post-synthesis results MATCH.")
        else:
            print("  [FAIL] Pre- and post-synthesis results MISMATCH!")
            print("  Possible causes:")
            print("    1. Synthesis optimization changed logic behavior")
            print("    2. Timing issues (setup/hold violations in gate-level)")
            print("    3. Uninitialized registers in gate-level netlist")
            print("    4. Memory initialization mismatch")
    else:
        print("  [INFO] Could not compare — missing one or both simulation logs.")


# ==============================================================================
# Clean
# ==============================================================================
def step_clean():
    """Remove all generated files."""
    print("\n[Clean] Removing generated files...")
    files = [
        NETLIST_FILE, VVP_OUT, VCD_FILE,
        YOSYS_OUT_LOG, IVERILOG_LOG, VVP_LOG,
    ]
    for f in files:
        if os.path.isfile(f):
            os.remove(f)
            print(f"  rm {f}")
    print("[Clean] Done.")


# ==============================================================================
# Main
# ==============================================================================
def main():
    parser = argparse.ArgumentParser(
        description="tinyriscv Post-Synthesis Simulation Flow"
    )
    parser.add_argument("--synth", action="store_true",
                        help="Run yosys synthesis (otherwise reuse existing netlist)")
    parser.add_argument("--clean", action="store_true",
                        help="Remove all generated files and exit")
    parser.add_argument("--bin", type=str, default=None,
                        help="Path to test program (.bin file, auto-converted to .data)")
    args = parser.parse_args()

    print("=" * 60)
    print("  tinyriscv Post-Synthesis Simulation Flow")
    print("=" * 60)

    if args.clean:
        step_clean()
        return 0

    # ------------------------------------------------------------------
    # 0. Pre-flight checks
    # ------------------------------------------------------------------
    print("\n[Pre-flight] Checking tools...")
    if not check_tools():
        return 1

    # Handle test program
    if args.bin:
        print(f"\n[Pre-flight] Converting test program: {args.bin}")
        bin_to_mem = os.path.join(PROJ_ROOT, "tools", "BinToMem_CLI.py")
        if os.path.isfile(bin_to_mem):
            subprocess.run(["python3", bin_to_mem, args.bin,
                            os.path.join(SCRIPT_DIR, "..", "inst.data")])
        else:
            print(f"  [WARN] BinToMem_CLI.py not found, skipping conversion")

    # ------------------------------------------------------------------
    # 1. Synthesis
    # ------------------------------------------------------------------
    if args.synth or not os.path.isfile(NETLIST_FILE):
        if not step_synth():
            return 1
    else:
        print(f"\n[Synthesis] Skipped (use --synth to re-synthesize)")
        print(f"  Using existing netlist: {NETLIST_FILE}")

    # ------------------------------------------------------------------
    # 2. Compile
    # ------------------------------------------------------------------
    if not step_compile():
        return 1

    # ------------------------------------------------------------------
    # 3. Simulate
    # ------------------------------------------------------------------
    if not step_simulate():
        # Don't exit on simulation failure — still compare
        pass

    # ------------------------------------------------------------------
    # 4. Compare
    # ------------------------------------------------------------------
    step_compare()

    print("\n" + "=" * 60)
    print("  Post-Synthesis Flow Complete")
    print(f"  Logs: {SCRIPT_DIR}/")
    print(f"    yosys_synth.log  — synthesis log")
    print(f"    iverilog_post.log — compilation log")
    print(f"    vvp_post.log     — simulation output")
    print(f"  VCD:  {VCD_FILE}")
    print("=" * 60)

    return 0


if __name__ == "__main__":
    sys.exit(main())
