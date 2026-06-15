 /*
 Copyright 2019 Blue Liang, liangkangnan@163.com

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

`include "../core/defines.v"

// ram module
// ASIC-ready: behavioral model for simulation, SRAM macro for synthesis
// To use ASIC SRAM: add `+define+ASIC to synthesis tool invocation
// The SRAM macro must have: CLK, CEN, WEN, A, D, Q  ports (single-port)
module ram(

    input wire clk,
    input wire rst,

    input wire we_i,                   // write enable
    input wire[`MemAddrBus] addr_i,    // addr
    input wire[`MemBus] data_i,

    output reg[`MemBus] data_o         // read data

    );

`ifdef ASIC
    // ---------------------------------------------------------------
    // ASIC synthesis path: Foundry SRAM macro instantiation
    // Required SRAM: 4096 words x 32 bits, single-port, sync read
    // Replace "FOUNDRY_SRAM_SP_4096X32" with actual foundry SRAM cell
    // Port mapping to standard SRAM compiler interface:
    //   CLK -> clk, CEN -> 1'b0 (active low chip enable)
    //   WEN -> ~we_i (active low write enable)
    //   A   -> addr_i[$clog2(`MemNum)-1+2:2]
    //   D   -> data_i, Q -> data_o
    // ---------------------------------------------------------------
    wire sram_cen = 1'b0;             // always enabled
    wire sram_wen = ~we_i;            // active low write enable
    wire [11:0] sram_addr = addr_i[13:2];  // 4096 words = 12-bit addr

    // NOTE: Uncomment and replace with actual foundry SRAM instance
    // FOUNDRY_SRAM_SP_4096X32 u_sram (
    //     .CLK  (clk),
    //     .CEN  (sram_cen),
    //     .WEN  (sram_wen),
    //     .A    (sram_addr),
    //     .D    (data_i),
    //     .Q    (data_o)
    // );

    // Fallback: register inference (flops, for debug synthesis only)
    reg[`MemBus] _ram[0:`MemNum - 1];

    always @ (posedge clk) begin
        if (we_i == `WriteEnable) begin
            _ram[addr_i[31:2]] <= data_i;
        end
    end

    always @ (posedge clk) begin
        if (rst == `RstEnable) begin
            data_o <= `ZeroWord;
        end else begin
            data_o <= _ram[addr_i[31:2]];
        end
    end

`else
    // ---------------------------------------------------------------
    // Simulation / FPGA path: behavioral model with combinational read
    // ---------------------------------------------------------------
    reg[`MemBus] _ram[0:`MemNum - 1];
    // synopsys translate_off
    // For simulation: $readmemh can access this array via hierarchy
    // Path: tinyriscv_soc_top_0.u_ram._ram
    // synopsys translate_on


    always @ (posedge clk) begin
        if (we_i == `WriteEnable) begin
            _ram[addr_i[31:2]] <= data_i;
        end
    end

    always @ (*) begin
        if (rst == `RstEnable) begin
            data_o = `ZeroWord;
        end else begin
            data_o = _ram[addr_i[31:2]];
        end
    end
`endif

endmodule
