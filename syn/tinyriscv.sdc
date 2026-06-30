# ============================================================================
# tinyriscv SDC Constraints File
#
# Target:     tinyriscv_soc_top
# Process:    ASIC synthesis / P&R (compatible with Design Compiler, Genus)
# Clock:      clk  = external oscillator (e.g. 50 MHz)
#             jtag_TCK = external JTAG clock (e.g. 10 MHz)
# ============================================================================

# ============================================================================
# 1. Clock Definitions
# ============================================================================

# Main system clock — external oscillator input
# Adjust period for your target frequency
create_clock -name clk -period 20.0 [get_ports clk]

# JTAG clock — external debugger input
create_clock -name jtag_TCK -period 100.0 [get_ports jtag_TCK]

# ============================================================================
# 2. Generated Clocks
# ============================================================================

# SPI clock: derived from clk by integer division inside spi.v
# spi_clk toggles on posedge clk at clk/(2*(div_cnt+1)) frequency
# Worst case: div_cnt=0 => spi_clk = clk/2 = 25 MHz (with 50 MHz clk)
# Mark as generated clock so P&R knows its timing relationship to clk
create_generated_clock -name spi_clk -source [get_ports clk] \
    -divide_by 2 [get_ports spi_clk]

# ============================================================================
# 3. Clock Groups — Asynchronous Domains
# ============================================================================

# clk and jtag_TCK are asynchronous — CDC handled by full_handshake_rx/tx
# All paths between them are false paths
set_clock_groups -asynchronous \
    -group [get_clocks clk] \
    -group [get_clocks jtag_TCK]

# spi_clk is synchronous to clk, so it's in the clk group
# If you want to treat spi_clk output paths separately, add it here:
# set_clock_groups -asynchronous \
#     -group [get_clocks {clk spi_clk}] \
#     -group [get_clocks jtag_TCK]

# ============================================================================
# 4. Reset Constraints
# ============================================================================

# rst is an asynchronous reset input (active low)
# It should be synchronized internally by reset_sync before use
set_input_delay -clock clk -add_delay 1.0 [get_ports rst]

# ============================================================================
# 5. Input Delay Constraints
# ============================================================================

# --- JTAG inputs (synchronous to jtag_TCK) ---
set_input_delay -clock jtag_TCK -add_delay 4.0 [get_ports jtag_TMS]
set_input_delay -clock jtag_TCK -add_delay 4.0 [get_ports jtag_TDI]

# --- UART input (synchronous to clk, from external UART device) ---
# UART RX typically comes from an async serial line
# Use generous timing since UART is low-speed (115200 baud typical)
set_input_delay -clock clk -add_delay 10.0 [get_ports uart_rx_pin]

# --- UART debug pin (synchronous to clk, configuration strap) ---
set_input_delay -clock clk -add_delay 5.0 [get_ports uart_debug_pin]

# --- SPI MISO (from SPI slave device, launched by spi_clk) ---
# The SPI slave launches data on spi_clk edge; we capture on clk edge
# Use generous margin since spi_clk is derived from clk
set_input_delay -clock clk -add_delay 15.0 [get_ports spi_miso]

# ============================================================================
# 6. Output Delay Constraints
# ============================================================================

# --- JTAG output (synchronous to jtag_TCK) ---
set_output_delay -clock jtag_TCK -add_delay 4.0 [get_ports jtag_TDO]

# --- UART output ---
set_output_delay -clock clk -add_delay 10.0 [get_ports uart_tx_pin]

# --- SPI outputs (captured by external SPI slave on spi_clk edge) ---
set_output_delay -clock clk -add_delay 15.0 [get_ports spi_mosi]
set_output_delay -clock clk -add_delay 15.0 [get_ports spi_ss]

# --- SPI clock output ---
set_output_delay -clock clk -add_delay 10.0 [get_ports spi_clk]

# --- Test/debug indicators ---
# over, succ, halted_ind are LED-style indicators, not timing-critical
set_output_delay -clock clk -add_delay 50.0 [get_ports over]
set_output_delay -clock clk -add_delay 50.0 [get_ports succ]
set_output_delay -clock clk -add_delay 50.0 [get_ports halted_ind]

# ============================================================================
# 7. GPIO Constraints (bidirectional)
# ============================================================================

# GPIO input path
set_input_delay -clock clk -add_delay 15.0 [get_ports gpio]

# GPIO output path
set_output_delay -clock clk -add_delay 15.0 [get_ports gpio]

# ============================================================================
# 8. False Paths
# ============================================================================

# Test indicators are asynchronous to external observer
set_false_path -to [get_ports {over succ halted_ind}]

# CDC paths between clk and jtag_TCK domains are already handled by
# set_clock_groups -asynchronous above, but add explicit false paths
# for any remaining async crossings
set_false_path -from [get_clocks clk] -to [get_clocks jtag_TCK]
set_false_path -from [get_clocks jtag_TCK] -to [get_clocks clk]

# ============================================================================
# 9. Multi-cycle Paths
# ============================================================================

# UART TX/RX data paths: UART runs at much lower speed than clk
# At 115200 baud with 50 MHz clk, there are ~434 cycles per bit
# Use multi-cycle of 100 for generous margin
set_multicycle_path -setup 100 -from [get_ports uart_rx_pin] -to [all_registers]
set_multicycle_path -hold  99  -from [get_ports uart_rx_pin] -to [all_registers]
set_multicycle_path -setup 100 -from [all_registers] -to [get_ports uart_tx_pin]
set_multicycle_path -hold  99  -from [all_registers] -to [get_ports uart_tx_pin]

# ============================================================================
# 10. Ideal Network / Don't Touch
# ============================================================================

# Reset tree — synthesis tool will build buffer tree
# If using a custom reset tree, add:
# set_ideal_network -no_propagate [get_ports rst]

# Clock tree is built by P&R tool, mark as ideal during synthesis
set_ideal_network [get_ports clk]
set_ideal_network [get_ports jtag_TCK]

# ============================================================================
# 11. Operating Conditions (foundry-specific — adjust as needed)
# ============================================================================

# Example for a typical 28nm process, SS corner, 125C
# set_operating_conditions -library <your_lib> SS_125C
# set_wire_load_mode top

# ============================================================================
# 12. DRC Constraints
# ============================================================================

# Max transition time (typical ASIC requirement)
set_max_transition 0.5 [current_design]

# Max capacitance
set_max_capacitance 0.3 [current_design]

# Max fanout
set_max_fanout 32 [current_design]

# ============================================================================
# 13. Clock Uncertainty (timing margin)
# ============================================================================

# Add clock uncertainty for jitter + skew margin
# Adjust based on your PLL/clock source characteristics
set_clock_uncertainty -setup 0.3 [get_clocks clk]
set_clock_uncertainty -hold  0.1 [get_clocks clk]
set_clock_uncertainty -setup 0.5 [get_clocks jtag_TCK]
set_clock_uncertainty -hold  0.2 [get_clocks jtag_TCK]

# ============================================================================
# 14. Input/Output Transition (slew) Constraints
# ============================================================================

set_input_transition 0.5 [all_inputs]
set_output_load 0.05 [all_outputs]
