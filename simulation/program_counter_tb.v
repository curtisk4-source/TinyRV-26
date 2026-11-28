`timescale 1ns/1ps

module program_counter_tb;

reg clk;
reg reset;
reg enable;
reg load_pc;

reg [31:0] start_pc;
reg [31:0] next_pc;

wire [31:0] pc;

integer passed;
integer failed;

// Device under test
program_counter uut (
    .clk(clk),
    .reset(reset),
    .enable(enable),
    .load_pc(load_pc),
    .start_pc(start_pc),
    .next_pc(next_pc),
    .pc(pc)
);

// Generate a 10 ns clock period
always #5 clk = ~clk;

// Compare current PC against expected value
task check_pc;
    input [31:0] expected;
    input [255:0] test_name;

    begin
        if (pc === expected) begin
            $display("PASS: %0s | Expected: %h | Actual: %h",
                test_name, expected, pc);
            passed = passed + 1;
        end
        else begin
            $display("FAIL: %0s | Expected: %h | Actual: %h",
                test_name, expected, pc);
            failed = failed + 1;
        end
    end
endtask

// Update PC on the next active clock edge
task update_pc;
    input [31:0] value;
    input [31:0] expected;
    input [255:0] test_name;

    begin
        @(negedge clk);

        next_pc = value;
        enable = 1'b1;
        load_pc = 1'b0;

        @(posedge clk);
        #1;

        check_pc(expected, test_name);
    end
endtask

// Load start_pc into PC
task load_program_counter;
    input [31:0] value;
    input [31:0] expected;
    input [255:0] test_name;

    begin
        @(negedge clk);

        start_pc = value;
        load_pc = 1'b1;

        @(posedge clk);
        #1;

        check_pc(expected, test_name);

        load_pc = 1'b0;
    end
endtask

initial begin

    $dumpfile("program_counter.vcd");
    $dumpvars(0, program_counter_tb);

    clk = 0;
    reset = 0;
    enable = 0;
    load_pc = 0;

    start_pc = 0;
    next_pc = 0;

    passed = 0;
    failed = 0;

    // --------------------------------------------------
    // TEST GROUP 1: Initial reset
    // --------------------------------------------------

    @(negedge clk);

    reset = 1;
    start_pc = 32'd0;

    @(posedge clk);
    #1;

    check_pc(32'd0, "Initial reset to zero");

    // --------------------------------------------------
    // TEST GROUP 2: Reset to configurable start address
    // --------------------------------------------------

    @(negedge clk);

    start_pc = 32'd256;

    @(posedge clk);
    #1;

    check_pc(32'd256, "Reset to configurable start PC");

    // --------------------------------------------------
    // TEST GROUP 3: Normal execution
    // --------------------------------------------------

    @(negedge clk);
    reset = 0;

    update_pc(32'd260, 32'd260, "Initial PC update");

    update_pc(32'd264, 32'd264, "Second PC update");

    update_pc(32'd268, 32'd268, "Third PC update");

    // --------------------------------------------------
    // TEST GROUP 4: Non-sequential PC updates
    // --------------------------------------------------

    update_pc(32'd100, 32'd100, "Forward PC jump");

    update_pc(32'd1024, 32'd1024, "Large forward jump");

    update_pc(32'd64, 32'd64, "Backward PC jump");

    update_pc(32'd0, 32'd0, "PC update to zero");

    // --------------------------------------------------
    // TEST GROUP 5: Boundary-value testing
    // --------------------------------------------------

    update_pc(32'h00000001, 32'h00000001,
        "Minimum nonzero PC");

    update_pc(32'h7FFFFFFF, 32'h7FFFFFFF,
        "Maximum signed positive PC");

    update_pc(32'h80000000, 32'h80000000,
        "Minimum signed negative pattern");

    update_pc(32'hFFFFFFFF, 32'hFFFFFFFF,
        "Maximum unsigned PC");

    // --------------------------------------------------
    // TEST GROUP 6: Repeated PC values
    // --------------------------------------------------

    update_pc(32'd128, 32'd128, "Initial repeated value");

    update_pc(32'd128, 32'd128, "Repeated identical PC");

    update_pc(32'd128, 32'd128, "Third identical PC");

    // --------------------------------------------------
    // TEST GROUP 7: Enable disabled
    // --------------------------------------------------

    @(negedge clk);

    enable = 1'b0;
    next_pc = 32'd512;

    @(posedge clk);
    #1;

    check_pc(32'd128, "Disabled enable holds PC");

    @(negedge clk);

    next_pc = 32'd1024;

    @(posedge clk);
    #1;

    check_pc(32'd128, "PC remains unchanged while disabled");

    // --------------------------------------------------
    // TEST GROUP 8: Enable reactivated
    // --------------------------------------------------

    @(negedge clk);

    enable = 1'b1;

    @(posedge clk);
    #1;

    check_pc(32'd1024, "PC updates after enable reactivated");

    // --------------------------------------------------
    // TEST GROUP 9: Load PC functionality
    // --------------------------------------------------

    load_program_counter(32'd2048, 32'd2048,
        "Load PC with start address");

    load_program_counter(32'd4096, 32'd4096,
        "Load PC with new start address");

    load_program_counter(32'd0, 32'd0,
        "Load PC with zero");

    // --------------------------------------------------
    // TEST GROUP 10: Load PC priority over enable
    // --------------------------------------------------

    @(negedge clk);

    enable = 1'b1;
    load_pc = 1'b1;

    start_pc = 32'd8192;
    next_pc = 32'd16384;

    @(posedge clk);
    #1;

    check_pc(32'd8192, "Load PC takes priority over enable");

    load_pc = 1'b0;

    // --------------------------------------------------
    // TEST GROUP 11: Load PC when enable is disabled
    // --------------------------------------------------

    @(negedge clk);

    enable = 1'b0;
    load_pc = 1'b1;
    start_pc = 32'd12288;

    @(posedge clk);
    #1;

    check_pc(32'd12288, "Load PC works when enable is disabled");

    load_pc = 1'b0;

    // --------------------------------------------------
    // TEST GROUP 12: Reset priority over load and enable
    // --------------------------------------------------

    @(negedge clk);

    reset = 1'b1;
    enable = 1'b1;
    load_pc = 1'b1;

    start_pc = 32'd32768;
    next_pc = 32'd65536;

    @(posedge clk);
    #1;

    check_pc(32'd32768,
        "Reset takes priority over load and enable");

    // --------------------------------------------------
    // TEST GROUP 13: Reset during normal execution
    // --------------------------------------------------

    @(negedge clk);

    reset = 1'b0;
    load_pc = 1'b0;
    enable = 1'b1;

    next_pc = 32'd100000;

    @(posedge clk);
    #1;

    check_pc(32'd100000, "Normal execution after reset");

    @(negedge clk);

    reset = 1'b1;
    start_pc = 32'd512;

    @(posedge clk);
    #1;

    check_pc(32'd512, "Reset overrides next PC");

    // --------------------------------------------------
    // TEST GROUP 14: Reset release and recovery
    // --------------------------------------------------

    @(negedge clk);

    reset = 1'b0;
    enable = 1'b1;

    update_pc(32'd516, 32'd516,
        "PC recovery after reset");

    update_pc(32'd520, 32'd520,
        "Second update after reset");

    // --------------------------------------------------
    // TEST GROUP 15: Hold PC when all controls disabled
    // --------------------------------------------------

    @(negedge clk);

    enable = 1'b0;
    load_pc = 1'b0;
    reset = 1'b0;

    next_pc = 32'd999999;
    start_pc = 32'd888888;

    @(posedge clk);
    #1;

    check_pc(32'd520, "PC holds when all controls disabled");

    // --------------------------------------------------
    // TEST GROUP 16: Repeated reset
    // --------------------------------------------------

    @(negedge clk);

    reset = 1'b1;
    start_pc = 32'd256;

    @(posedge clk);
    #1;

    check_pc(32'd256, "Repeated reset to start address");

    @(negedge clk);

    reset = 1'b0;
    enable = 1'b1;

    update_pc(32'd260, 32'd260,
        "Execution after repeated reset");

    // --------------------------------------------------
    // FINAL RESULTS
    // --------------------------------------------------

    $display("");
    $display("========================================");
    $display("       PROGRAM COUNTER TEST RESULTS");
    $display("========================================");

    $display("Total tests : %0d", passed + failed);
    $display("Passed      : %0d", passed);
    $display("Failed      : %0d", failed);

    $display("========================================");

    if (failed == 0)
        $display("ALL PROGRAM COUNTER TESTS PASSED!");
    else
        $display("PROGRAM COUNTER TESTS FAILED!");

    $display("========================================");

    $finish;

end

endmodule
