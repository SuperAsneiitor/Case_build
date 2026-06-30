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

// tinyriscv soc顶层模块
//
// ASIC integration notes:
//   - All IO ports use pad wrappers (pad_input/pad_output/pad_bidir/pad_clock/pad_reset)
//     which are transparent in simulation and replaced with foundry pad cells in
//     ASIC synthesis (via `+define+ASIC).
//   - External async reset rst is synchronized using reset_sync for the main
//     clk domain. JTAG domain reset is also synchronized to jtag_TCK.
//   - Memory (ROM/RAM) modules are ASIC-ready with SRAM macro templates
//     inside `ifdef ASIC guards.
module tinyriscv_soc_top(

    input wire clk,
    input wire rst,

    output reg over,         // 测试是否完成信号
    output reg succ,         // 测试是否成功信号

    output wire halted_ind,  // jtag是否已经halt住CPU信号

    input wire uart_debug_pin, // 串口下载使能引脚

    output wire uart_tx_pin, // UART发送引脚
    input wire uart_rx_pin,  // UART接收引脚
    inout wire[1:0] gpio,    // GPIO引脚

    input wire jtag_TCK,     // JTAG TCK引脚
    input wire jtag_TMS,     // JTAG TMS引脚
    input wire jtag_TDI,     // JTAG TDI引脚
    output wire jtag_TDO,    // JTAG TDO引脚

    input wire spi_miso,     // SPI MISO引脚
    output wire spi_mosi,    // SPI MOSI引脚
    output wire spi_ss,      // SPI SS引脚
    output wire spi_clk      // SPI CLK引脚

    );


    // ========================================================================
    // Internal core signals (after pad ring, before pads)
    // ========================================================================
    wire clk_core;
    wire rst_pad_core;       // reset after pad, before sync
    wire rst_core;           // synchronized reset for main domain
    wire jtag_rst_core;      // synchronized reset for JTAG domain

    wire halted_ind_core;
    wire uart_debug_pin_core;
    wire uart_tx_pin_core;
    wire uart_rx_pin_core;
    wire [1:0] gpio_core_out;
    wire [1:0] gpio_core_in;
    wire [1:0] gpio_oen;
    wire jtag_TCK_core;
    wire jtag_TMS_core;
    wire jtag_TDI_core;
    wire jtag_TDO_core;
    wire spi_miso_core;
    wire spi_mosi_core;
    wire spi_ss_core;
    wire spi_clk_core;

    // ========================================================================
    // Pad Ring (transparent in simulation, foundry pad cells in ASIC)
    // ========================================================================

    // Clock pad
    pad_clock u_pad_clk (
        .pad (clk),
        .core(clk_core)
    );

    // Reset pad
    pad_reset u_pad_rst (
        .pad (rst),
        .core(rst_pad_core)
    );

    // Reset synchronizers — one per clock domain
    reset_sync #(.SYNC_STAGES(2)) u_rst_sync_main (
        .clk    (clk_core),
        .rst_n_i(rst_pad_core),
        .rst_n_o(rst_core)
    );

    reset_sync #(.SYNC_STAGES(2)) u_rst_sync_jtag (
        .clk    (jtag_TCK_core),
        .rst_n_i(rst_pad_core),
        .rst_n_o(jtag_rst_core)
    );

    // Output pads
    pad_output u_pad_halted_ind (
        .core(halted_ind_core),
        .pad (halted_ind)
    );

    pad_output u_pad_uart_tx (
        .core(uart_tx_pin_core),
        .pad (uart_tx_pin)
    );

    pad_output u_pad_jtag_tdo (
        .core(jtag_TDO_core),
        .pad (jtag_TDO)
    );

    pad_output u_pad_spi_mosi (
        .core(spi_mosi_core),
        .pad (spi_mosi)
    );

    pad_output u_pad_spi_ss (
        .core(spi_ss_core),
        .pad (spi_ss)
    );

    pad_output u_pad_spi_clk (
        .core(spi_clk_core),
        .pad (spi_clk)
    );

    // Input pads
    pad_input u_pad_uart_debug (
        .pad (uart_debug_pin),
        .core(uart_debug_pin_core)
    );

    pad_input u_pad_uart_rx (
        .pad (uart_rx_pin),
        .core(uart_rx_pin_core)
    );

    pad_input u_pad_jtag_tck (
        .pad (jtag_TCK),
        .core(jtag_TCK_core)
    );

    pad_input u_pad_jtag_tms (
        .pad (jtag_TMS),
        .core(jtag_TMS_core)
    );

    pad_input u_pad_jtag_tdi (
        .pad (jtag_TDI),
        .core(jtag_TDI_core)
    );

    pad_input u_pad_spi_miso (
        .pad (spi_miso),
        .core(spi_miso_core)
    );

    // Bidirectional GPIO pads
    pad_bidir u_pad_gpio0 (
        .pad     (gpio[0]),
        .core_out(gpio_core_out[0]),
        .core_in (gpio_core_in[0]),
        .oen     (gpio_oen[0])
    );

    pad_bidir u_pad_gpio1 (
        .pad     (gpio[1]),
        .core_out(gpio_core_out[1]),
        .core_in (gpio_core_in[1]),
        .oen     (gpio_oen[1])
    );


    // ========================================================================
    // Bus Fabric (RIB) and Peripheral Interconnect
    // ========================================================================

    // master 0 interface
    wire[`MemAddrBus] m0_addr_i;
    wire[`MemBus] m0_data_i;
    wire[`MemBus] m0_data_o;
    wire m0_req_i;
    wire m0_we_i;

    // master 1 interface
    wire[`MemAddrBus] m1_addr_i;
    wire[`MemBus] m1_data_i;
    wire[`MemBus] m1_data_o;
    wire m1_req_i;
    wire m1_we_i;

    // master 2 interface
    wire[`MemAddrBus] m2_addr_i;
    wire[`MemBus] m2_data_i;
    wire[`MemBus] m2_data_o;
    wire m2_req_i;
    wire m2_we_i;

    // master 3 interface
    wire[`MemAddrBus] m3_addr_i;
    wire[`MemBus] m3_data_i;
    wire[`MemBus] m3_data_o;
    wire m3_req_i;
    wire m3_we_i;

    // slave 0 interface
    wire[`MemAddrBus] s0_addr_o;
    wire[`MemBus] s0_data_o;
    wire[`MemBus] s0_data_i;
    wire s0_we_o;

    // slave 1 interface
    wire[`MemAddrBus] s1_addr_o;
    wire[`MemBus] s1_data_o;
    wire[`MemBus] s1_data_i;
    wire s1_we_o;

    // slave 2 interface
    wire[`MemAddrBus] s2_addr_o;
    wire[`MemBus] s2_data_o;
    wire[`MemBus] s2_data_i;
    wire s2_we_o;

    // slave 3 interface
    wire[`MemAddrBus] s3_addr_o;
    wire[`MemBus] s3_data_o;
    wire[`MemBus] s3_data_i;
    wire s3_we_o;

    // slave 4 interface
    wire[`MemAddrBus] s4_addr_o;
    wire[`MemBus] s4_data_o;
    wire[`MemBus] s4_data_i;
    wire s4_we_o;

    // slave 5 interface
    wire[`MemAddrBus] s5_addr_o;
    wire[`MemBus] s5_data_o;
    wire[`MemBus] s5_data_i;
    wire s5_we_o;

    // rib
    wire rib_hold_flag_o;

    // jtag
    wire jtag_halt_req_o;
    wire jtag_reset_req_o;
    wire[`RegAddrBus] jtag_reg_addr_o;
    wire[`RegBus] jtag_reg_data_o;
    wire jtag_reg_we_o;
    wire[`RegBus] jtag_reg_data_i;

    // tinyriscv
    wire[`INT_BUS] int_flag;

    // timer0
    wire timer0_int;

    // gpio
    wire[1:0] io_in;
    wire[31:0] gpio_ctrl;
    wire[31:0] gpio_data;

    // tinyriscv test signals
    wire[`RegBus] test_over_core;
    wire[`RegBus] test_succ_core;

    assign int_flag = {7'h0, timer0_int};

    // 低电平点亮LED
    // 低电平表示已经halt住CPU
    assign halted_ind_core = ~jtag_halt_req_o;

    // GPIO control — direction is controlled by gpio_ctrl register bits
    // gpio_ctrl[1:0] = 01 → gpio[0] output, driven by gpio_data[0]
    // gpio_ctrl[3:2] = 01 → gpio[1] output, driven by gpio_data[1]
    // otherwise → input (high-Z)
    assign gpio_core_out[0] = gpio_data[0];
    assign gpio_oen[0]      = (gpio_ctrl[1:0] != 2'b01);  // 1 = disable output
    assign io_in[0]          = gpio_core_in[0];

    assign gpio_core_out[1] = gpio_data[1];
    assign gpio_oen[1]      = (gpio_ctrl[3:2] != 2'b01);
    assign io_in[1]          = gpio_core_in[1];


    always @ (posedge clk_core) begin
        if (rst_core == `RstEnable) begin
            over <= 1'b1;
            succ <= 1'b1;
        end else begin
            over <= ~test_over_core;  // when = 1, run over
            succ <= ~test_succ_core;  // when = 1, run succ, otherwise fail
        end
    end

    // tinyriscv处理器核模块例化
    tinyriscv u_tinyriscv(
        .clk(clk_core),
        .rst(rst_core),
        .rib_ex_addr_o(m0_addr_i),
        .rib_ex_data_i(m0_data_o),
        .rib_ex_data_o(m0_data_i),
        .rib_ex_req_o(m0_req_i),
        .rib_ex_we_o(m0_we_i),

        .rib_pc_addr_o(m1_addr_i),
        .rib_pc_data_i(m1_data_o),

        .jtag_reg_addr_i(jtag_reg_addr_o),
        .jtag_reg_data_i(jtag_reg_data_o),
        .jtag_reg_we_i(jtag_reg_we_o),
        .jtag_reg_data_o(jtag_reg_data_i),

        .rib_hold_flag_i(rib_hold_flag_o),
        .jtag_halt_flag_i(jtag_halt_req_o),
        .jtag_reset_flag_i(jtag_reset_req_o),

        .int_i(int_flag),
        .test_over_o(test_over_core),
        .test_succ_o(test_succ_core)
    );

    // rom模块例化
    rom u_rom(
        .clk(clk_core),
        .rst(rst_core),
        .we_i(s0_we_o),
        .addr_i(s0_addr_o),
        .data_i(s0_data_o),
        .data_o(s0_data_i)
    );

    // ram模块例化
    ram u_ram(
        .clk(clk_core),
        .rst(rst_core),
        .we_i(s1_we_o),
        .addr_i(s1_addr_o),
        .data_i(s1_data_o),
        .data_o(s1_data_i)
    );

    // timer模块例化
    timer timer_0(
        .clk(clk_core),
        .rst(rst_core),
        .data_i(s2_data_o),
        .addr_i(s2_addr_o),
        .we_i(s2_we_o),
        .data_o(s2_data_i),
        .int_sig_o(timer0_int)
    );

    // uart模块例化
    uart uart_0(
        .clk(clk_core),
        .rst(rst_core),
        .we_i(s3_we_o),
        .addr_i(s3_addr_o),
        .data_i(s3_data_o),
        .data_o(s3_data_i),
        .tx_pin(uart_tx_pin_core),
        .rx_pin(uart_rx_pin_core)
    );

    // gpio模块例化
    gpio gpio_0(
        .clk(clk_core),
        .rst(rst_core),
        .we_i(s4_we_o),
        .addr_i(s4_addr_o),
        .data_i(s4_data_o),
        .data_o(s4_data_i),
        .io_pin_i(io_in),
        .reg_ctrl(gpio_ctrl),
        .reg_data(gpio_data)
    );

    // spi模块例化
    spi spi_0(
        .clk(clk_core),
        .rst(rst_core),
        .data_i(s5_data_o),
        .addr_i(s5_addr_o),
        .we_i(s5_we_o),
        .data_o(s5_data_i),
        .spi_mosi(spi_mosi_core),
        .spi_miso(spi_miso_core),
        .spi_ss(spi_ss_core),
        .spi_clk(spi_clk_core)
    );

    // rib模块例化
    rib u_rib(
        .clk(clk_core),
        .rst(rst_core),

        // master 0 interface
        .m0_addr_i(m0_addr_i),
        .m0_data_i(m0_data_i),
        .m0_data_o(m0_data_o),
        .m0_req_i(m0_req_i),
        .m0_we_i(m0_we_i),

        // master 1 interface
        .m1_addr_i(m1_addr_i),
        .m1_data_i(`ZeroWord),
        .m1_data_o(m1_data_o),
        .m1_req_i(`RIB_REQ),
        .m1_we_i(`WriteDisable),

        // master 2 interface
        .m2_addr_i(m2_addr_i),
        .m2_data_i(m2_data_i),
        .m2_data_o(m2_data_o),
        .m2_req_i(m2_req_i),
        .m2_we_i(m2_we_i),

        // master 3 interface
        .m3_addr_i(m3_addr_i),
        .m3_data_i(m3_data_i),
        .m3_data_o(m3_data_o),
        .m3_req_i(m3_req_i),
        .m3_we_i(m3_we_i),

        // slave 0 interface
        .s0_addr_o(s0_addr_o),
        .s0_data_o(s0_data_o),
        .s0_data_i(s0_data_i),
        .s0_we_o(s0_we_o),

        // slave 1 interface
        .s1_addr_o(s1_addr_o),
        .s1_data_o(s1_data_o),
        .s1_data_i(s1_data_i),
        .s1_we_o(s1_we_o),

        // slave 2 interface
        .s2_addr_o(s2_addr_o),
        .s2_data_o(s2_data_o),
        .s2_data_i(s2_data_i),
        .s2_we_o(s2_we_o),

        // slave 3 interface
        .s3_addr_o(s3_addr_o),
        .s3_data_o(s3_data_o),
        .s3_data_i(s3_data_i),
        .s3_we_o(s3_we_o),

        // slave 4 interface
        .s4_addr_o(s4_addr_o),
        .s4_data_o(s4_data_o),
        .s4_data_i(s4_data_i),
        .s4_we_o(s4_we_o),

        // slave 5 interface
        .s5_addr_o(s5_addr_o),
        .s5_data_o(s5_data_o),
        .s5_data_i(s5_data_i),
        .s5_we_o(s5_we_o),

        .hold_flag_o(rib_hold_flag_o)
    );

    // 串口下载模块例化
    uart_debug u_uart_debug(
        .clk(clk_core),
        .rst(rst_core),
        .debug_en_i(uart_debug_pin_core),
        .req_o(m3_req_i),
        .mem_we_o(m3_we_i),
        .mem_addr_o(m3_addr_i),
        .mem_wdata_o(m3_data_i),
        .mem_rdata_i(m3_data_o)
    );

    // jtag模块例化
    jtag_top #(
        .DMI_ADDR_BITS(6),
        .DMI_DATA_BITS(32),
        .DMI_OP_BITS(2)
    ) u_jtag_top(
        .clk(clk_core),
        .jtag_rst_n(jtag_rst_core),
        .jtag_pin_TCK(jtag_TCK_core),
        .jtag_pin_TMS(jtag_TMS_core),
        .jtag_pin_TDI(jtag_TDI_core),
        .jtag_pin_TDO(jtag_TDO_core),
        .reg_we_o(jtag_reg_we_o),
        .reg_addr_o(jtag_reg_addr_o),
        .reg_wdata_o(jtag_reg_data_o),
        .reg_rdata_i(jtag_reg_data_i),
        .mem_we_o(m2_we_i),
        .mem_addr_o(m2_addr_i),
        .mem_wdata_o(m2_data_i),
        .mem_rdata_i(m2_data_o),
        .op_req_o(m2_req_i),
        .halt_req_o(jtag_halt_req_o),
        .reset_req_o(jtag_reset_req_o)
    );

endmodule
