 /*
 Copyright 2024, ASIC Synthesis Wrapper

 Licensed under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License.
 You may obtain a copy of the License at

     http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software
 distributed under the License is distributed on an "AS IS" BASIS,
 WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 See the License for the specific language governing permissions and
 limitations under the License.
 */

// ============================================================================
// Input Pad Wrapper
//
// Simulation:   pass-through wire
// ASIC:         foundry input pad cell (ESD + level shifter + buffer)
//
// Usage: replace "FOUNDRY_PAD_INPUT" with actual foundry cell name
// ============================================================================
module pad_input (
    input  wire pad,     // external pad pin
    output wire core     // internal core signal
);

`ifdef ASIC
    // Foundry input pad cell instantiation
    // Typical foundry cells: PADCI, PDIDGZ, PDI, etc.
    // FOUNDRY_PAD_INPUT u_pad (
    //     .PAD  (pad),
    //     .C    (core)
    // );
    // Fallback - direct connection (simulation)
    assign core = pad;
`else
    // Simulation / FPGA: direct pass-through
    assign core = pad;
`endif

endmodule


// ============================================================================
// Output Pad Wrapper
//
// Simulation:   pass-through wire
// ASIC:         foundry output pad cell (ESD + driver + slew rate control)
//
// Usage: replace "FOUNDRY_PAD_OUTPUT" with actual foundry cell name
// ============================================================================
module pad_output (
    input  wire core,    // internal core signal
    output wire pad      // external pad pin
);

`ifdef ASIC
    // Foundry output pad cell instantiation
    // Typical foundry cells: PACCO, PDODGZ, PDO, etc.
    // FOUNDRY_PAD_OUTPUT u_pad (
    //     .I    (core),
    //     .PAD  (pad)
    // );
    // Fallback - direct connection (simulation)
    assign pad = core;
`else
    // Simulation / FPGA: direct pass-through
    assign pad = core;
`endif

endmodule


// ============================================================================
// Bidirectional Pad Wrapper
//
// Simulation:   tri-state buffer
// ASIC:         foundry bidirectional pad cell (ESD + driver + receiver + OEN)
//
// Usage: replace "FOUNDRY_PAD_BIDIR" with actual foundry cell name
// OEN:  1 = output disabled (pad is input / high-Z)
//        0 = output enabled  (pad is output, driven by core_out)
// ============================================================================
module pad_bidir (
    inout  wire pad,       // external bidirectional pad pin
    input  wire core_out,  // data from core to pad
    output wire core_in,   // data from pad to core
    input  wire oen        // output enable (active high: 1=disable, 0=enable)
);

`ifdef ASIC
    // Foundry bidirectional pad cell instantiation
    // Typical foundry cells: PBT, PBD, etc.
    // FOUNDRY_PAD_BIDIR u_pad (
    //     .PAD  (pad),
    //     .I    (core_out),
    //     .OEN  (oen),
    //     .C    (core_in)
    // );
    // Fallback - tri-state buffer (simulation)
    assign pad     = oen ? 1'bz : core_out;
    assign core_in = pad;
`else
    // Simulation / FPGA: tri-state buffer
    assign pad     = oen ? 1'bz : core_out;
    assign core_in = pad;
`endif

endmodule


// ============================================================================
// Clock Pad Wrapper
//
// Special pad for clock inputs: typically needs dedicated clock buffer,
// PLL input, or low-jitter characteristics.
//
// ============================================================================
module pad_clock (
    input  wire pad,     // external clock pad pin
    output wire core     // internal clock signal
);

`ifdef ASIC
    // Foundry clock input pad cell instantiation
    // Typically a dedicated analog pad with PLL input characteristics
    // FOUNDRY_PAD_CLOCK u_pad (
    //     .PAD  (pad),
    //     .C    (core)
    // );
    assign core = pad;
`else
    // Simulation / FPGA: direct pass-through
    assign core = pad;
`endif

endmodule


// ============================================================================
// Reset Pad Wrapper
//
// Reset pad: similar to input pad but may have glitch filter or
// Schmitt trigger for noise immunity.
//
// ============================================================================
module pad_reset (
    input  wire pad,     // external reset pad pin
    output wire core     // internal reset signal (to reset synchronizer)
);

`ifdef ASIC
    // Foundry reset pad cell (input pad with optional glitch filter)
    // FOUNDRY_PAD_RESET u_pad (
    //     .PAD  (pad),
    //     .C    (core)
    // );
    assign core = pad;
`else
    // Simulation / FPGA: direct pass-through
    assign core = pad;
`endif

endmodule
