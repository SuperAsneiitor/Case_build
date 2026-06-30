`timescale 1 ns / 1 ps

`include "defines.v"

// select one option only
`define TEST_PROG  1
//`define TEST_JTAG  1   // NOT supported in post-synthesis (hierarchical refs)

// ============================================================================
// Post-Synthesis Gate-Level Testbench
//
// Key differences from pre-synthesis tb:
//   1. Uses top-level ports (over/succ) instead of hierarchical regs[26]/regs[27]
//      because the register file is no longer hierarchically accessible after
//      synthesis.
//   2. JTAG test path is disabled — too many cross-module refs to internal nets.
//   3. ROM $readmemh still works if yosys memory -nomap is used.
// ============================================================================
module tinyriscv_soc_tb;

    reg clk;
    reg rst;

    always #10 clk = ~clk;     // 50MHz

    // ------------------------------------------------------------------------
    // Use top-level over/succ ports (synthesizable, always present)
    // instead of hierarchical u_tinyriscv.u_regs.regs[26]/[27]
    //
    // Note: over=0 means test done,  succ=0 means test passed
    //        (these are inverted relative to regs[26]/regs[27] values)
    // ------------------------------------------------------------------------
    wire over_dut = tinyriscv_soc_top_0.over;
    wire succ_dut = tinyriscv_soc_top_0.succ;

    // Monitor regs[3] (test number) via hierarchical reference — only works if
    // yosys preserves register names. If broken, the fail message omits testnum.
    wire [`RegBus] x3 =
        tinyriscv_soc_top_0.u_tinyriscv.u_regs.regs[3];

    integer r;

`ifdef TEST_JTAG
    // JTAG path is NOT supported in post-synthesis simulation.
    // The hierarchical references (ir_reg, dtm_req_valid, dmstatus, etc.)
    // refer to internal nets that are optimized/renamed during synthesis.
    // Use pre-synthesis simulation for JTAG testing.
    initial begin
        $display("ERROR: TEST_JTAG not supported in post-synthesis simulation.");
        $display("       Use pre-synthesis sim (sim_default_nowave.py) for JTAG.");
        $finish;
    end
`endif

    initial begin
        clk = 0;
        rst = `RstEnable;

        $display("==================================================");
        $display("  Post-Synthesis Gate-Level Simulation");
        $display("  Design: tinyriscv_soc_top");
        $display("==================================================");
        $display("test running (gate-level)...");
        #40
        rst = `RstDisable;
        #200

`ifdef TEST_PROG
        // Wait for test completion — over deasserts (1→0) when done
        // (original pre-synth waits for regs[26]==1;
        //  post-synth waits for top-level over port ==0)
        wait(over_dut == 1'b0)
        #100
        if (succ_dut == 1'b0) begin
            $display("~~~~~~~~~~~~~~~~~~~ TEST_PASS ~~~~~~~~~~~~~~~~~~~");
            $display("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
            $display("~~~~~~~~~ #####     ##     ####    #### ~~~~~~~~~");
            $display("~~~~~~~~~ #    #   #  #   #       #     ~~~~~~~~~");
            $display("~~~~~~~~~ #    #  #    #   ####    #### ~~~~~~~~~");
            $display("~~~~~~~~~ #####   ######       #       #~~~~~~~~~");
            $display("~~~~~~~~~ #       #    #  #    #  #    #~~~~~~~~~");
            $display("~~~~~~~~~ #       #    #   ####    #### ~~~~~~~~~");
            $display("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
        end else begin
            $display("~~~~~~~~~~~~~~~~~~~ TEST_FAIL ~~~~~~~~~~~~~~~~~~~~");
            $display("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
            $display("~~~~~~~~~~######    ##       #    #     ~~~~~~~~~~");
            $display("~~~~~~~~~~#        #  #      #    #     ~~~~~~~~~~");
            $display("~~~~~~~~~~#####   #    #     #    #     ~~~~~~~~~~");
            $display("~~~~~~~~~~#       ######     #    #     ~~~~~~~~~~");
            $display("~~~~~~~~~~#       #    #     #    #     ~~~~~~~~~~");
            $display("~~~~~~~~~~#       #    #     #    ######~~~~~~~~~~");
            $display("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
            $display("fail testnum = %2d", x3);
            // Dump all registers — only works if hierarchy preserved
            for (r = 0; r < 32; r = r + 1)
                $display("x%2d = 0x%x", r,
                    tinyriscv_soc_top_0.u_tinyriscv.u_regs.regs[r]);
        end
`endif

        $finish;
    end

    // sim timeout — gate-level may be slower, give extra time
    initial begin
        #5000000
        $display("!!! Time Out (5 ms) — gate-level sim may need more time.");
        $finish;
    end

    // read mem data (only works if yosys preserves _rom array)
    initial begin
        $readmemh ("../inst.data", tinyriscv_soc_top_0.u_rom._rom);
    end

    // generate wave file, used by gtkwave
    initial begin
        $dumpfile("tinyriscv_soc_tb_post_synth.vcd");
        $dumpvars(0, tinyriscv_soc_tb);
    end

    tinyriscv_soc_top tinyriscv_soc_top_0(
        .clk(clk),
        .rst(rst),
        .uart_debug_pin(1'b0)
    );

endmodule
