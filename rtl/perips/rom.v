 /*
 Copyright 2020 Blue Liang, liangkangnan@163.com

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


module rom(

    input wire clk,
    input wire rst,

    input wire we_i,                   // write enable
    input wire[`MemAddrBus] addr_i,    // addr
    input wire[`MemBus] data_i,

    output reg[`MemBus] data_o         // read data

    );

`ifdef ASIC
    // ---------------------------------------------------------------
    // ASIC synthesis path: Foundry ROM or SRAM macro instantiation
    // ROM can be: mask ROM (immutable), OTP, or initialized SRAM
    // If using SRAM as ROM: same as ram.v SRAM, preloaded via boot ROM
    // Required: 4096 words x 32 bits
    // Replace "FOUNDRY_ROM_4096X32" with actual foundry ROM cell
    // Port mapping:
    //   CLK -> clk, CEN -> 1'b0
    //   A   -> addr_i[$clog2(`RomNum)-1+2:2]
    //   Q   -> data_o
    // For writable ROM (SRAM-based): add WEN/D ports as in ram.v
    // ---------------------------------------------------------------
    wire            rom_cen  = 1'b0;
    wire [11:0]     rom_addr = addr_i[13:2];  // 4096 words = 12-bit addr

    // NOTE: Uncomment and replace with actual foundry ROM/SRAM instance
    // FOUNDRY_ROM_4096X32 u_rom (
    //     .CLK  (clk),
    //     .CEN  (rom_cen),
    //     .A    (rom_addr),
    //     .Q    (data_o)
    // );

    // Fallback: register inference (flops, for debug synthesis only)
    reg[`MemBus] _rom[0:`RomNum - 1];

    always @ (posedge clk) begin
        if (we_i == `WriteEnable) begin
            _rom[addr_i[31:2]] <= data_i;
        end
    end

    always @ (posedge clk) begin
        if (rst == `RstEnable) begin
            data_o <= `ZeroWord;
        end else begin
            data_o <= _rom[addr_i[31:2]];
        end
    end

`else
    // ---------------------------------------------------------------
    // Simulation / FPGA path: behavioral model with combinational read
    // ---------------------------------------------------------------
    reg[`MemBus] _rom[0:`RomNum - 1];
    // synopsys translate_off
    // For simulation: $readmemh can access _rom via hierarchy
    // Path: tinyriscv_soc_top_0.u_rom._rom
    // synopsys translate_on


    always @ (posedge clk) begin
        if (we_i == `WriteEnable) begin
            _rom[addr_i[31:2]] <= data_i;
        end
    end

    always @ (*) begin
        if (rst == `RstEnable) begin
            data_o = `ZeroWord;
        end else begin
            data_o = _rom[addr_i[31:2]];
        end
    end
`endif

endmodule
