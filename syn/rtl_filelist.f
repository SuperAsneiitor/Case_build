# ============================================================================
# tinyriscv RTL Filelist
#
# Usage:
#   Simulation (iverilog):  iverilog -f syn/rtl_filelist.f -o out.vvp
#   Synthesis (DC):          analyze -format verilog -f syn/rtl_filelist.f
#   Synthesis (Genus):       read_hdl -f syn/rtl_filelist.f
#
# File order: defines → utils → debug → perips → core → asic → soc
# ============================================================================

# ----------------------------------------------------------------------------
# Include path
# ----------------------------------------------------------------------------
+incdir+rtl/core

# ----------------------------------------------------------------------------
# 1. Global defines (macros, parameters)
# ----------------------------------------------------------------------------
rtl/core/defines.v

# ----------------------------------------------------------------------------
# 2. Utility modules (zero dependency on design logic)
# ----------------------------------------------------------------------------
rtl/utils/gen_dff.v
rtl/utils/gen_buf.v
rtl/utils/full_handshake_rx.v
rtl/utils/full_handshake_tx.v
rtl/utils/reset_sync.v

# ----------------------------------------------------------------------------
# 3. Debug / JTAG modules
# ----------------------------------------------------------------------------
rtl/debug/jtag_dm.v
rtl/debug/jtag_driver.v
rtl/debug/jtag_top.v
rtl/debug/uart_debug.v

# ----------------------------------------------------------------------------
# 4. Peripherals
# ----------------------------------------------------------------------------
rtl/perips/ram.v
rtl/perips/rom.v
rtl/perips/timer.v
rtl/perips/uart.v
rtl/perips/gpio.v
rtl/perips/spi.v

# ----------------------------------------------------------------------------
# 5. CPU Core
# ----------------------------------------------------------------------------
rtl/core/pc_reg.v
rtl/core/if_id.v
rtl/core/regs.v
rtl/core/id.v
rtl/core/id_ex.v
rtl/core/csr_reg.v
rtl/core/div.v
rtl/core/ctrl.v
rtl/core/ex.v
rtl/core/clint.v
rtl/core/rib.v
rtl/core/tinyriscv.v

# ----------------------------------------------------------------------------
# 6. ASIC wrappers (pad cells, simulation-transparent)
# ----------------------------------------------------------------------------
rtl/asic/pad_wrappers.v

# ----------------------------------------------------------------------------
# 7. Top-level SoC
# ----------------------------------------------------------------------------
rtl/soc/tinyriscv_soc_top.v
