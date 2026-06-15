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
// Reset Synchronizer — Asynchronous Assert, Synchronous Deassert
//
// Takes an asynchronous reset input (from pad) and produces a synchronized
// reset output that:
//   - Asserts immediately (async, no clock required)
//   - Deasserts synchronously to the target clock domain (avoids recovery/
//     removal timing violations)
//
// Uses a standard 2-flop synchronizer chain.  For higher reliability
// (e.g., automotive), increase SYNC_STAGES to 3 or 4.
//
// RESET POLARITY: active LOW reset (matching existing RstEnable = 1'b0)
//   - rst_n_i = 0  →  rst_n_o = 0  (reset asserted)
//   - rst_n_i = 1  →  rst_n_o = 1  (reset deasserted, after sync)
//
// Integration:
//   This module should be instantiated once per clock domain at the
//   top level, between the reset pad input and all internal logic.
// ============================================================================

module reset_sync #(
    parameter SYNC_STAGES = 2     // number of synchronizer stages (>=2)
) (
    input  wire clk,              // target clock domain
    input  wire rst_n_i,         // async reset input (active low, from pad)
    output wire rst_n_o          // synchronized reset output (active low)
);

    reg [SYNC_STAGES-1:0] sync_ff;

    // Active-low async assert on all flops
    // Deassert synchronized through the chain
    integer i;
    always @(posedge clk or negedge rst_n_i) begin
        if (!rst_n_i) begin
            // Async assert: all stages go to 0 immediately
            sync_ff <= {SYNC_STAGES{1'b0}};
        end else begin
            // Sync deassert: shift 1's through the chain
            sync_ff <= {sync_ff[SYNC_STAGES-2:0], 1'b1};
        end
    end

    assign rst_n_o = sync_ff[SYNC_STAGES-1];

endmodule
