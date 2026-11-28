`timescale 1ns/1ps

module writeback_tb;

reg [31:0] ALUResult;
reg [31:0] ReadData;
reg [31:0] PCPlus4;
reg [31:0] Immediate;
reg [1:0] WritebackSel;

wire [31:0] WriteData;

integer passed;
integer failed;

// Device under test
writeback uut (
    .ALUResult(ALUResult),
    .ReadData(ReadData),
    .PCPlus4(PCPlus4),
    .Immediate(Immediate),
    .WritebackSel(WritebackSel),
    .WriteData(WriteData)
);

// Compare actual output against expected output
task check_writeback;
    input [31:0] expected;
    input [255:0] test_name;

    begin
        if (WriteData === expected) begin
            $display("PASS: %0s | Expected: %h | Actual: %h",
                test_name, expected, WriteData);
            passed = passed + 1;
        end
        else begin
            $display("FAIL: %0s | Expected: %h | Actual: %h",
                test_name, expected, WriteData);
            failed = failed + 1;
        end
    end
endtask

// Apply inputs and check output
task run_test;
    input [31:0] alu_value;
    input [31:0] memory_value;
    input [31:0] pc_value;
    input [31:0] immediate_value;
    input [1:0] selection;
    input [31:0] expected;
    input [255:0] test_name;

    begin
        ALUResult = alu_value;
        ReadData = memory_value;
        PCPlus4 = pc_value;
        Immediate = immediate_value;
        WritebackSel = selection;

        #10;
        check_writeback(expected, test_name);
    end
endtask

initial begin

    $dumpfile("writeback.vcd");
    $dumpvars(0, writeback_tb);

    passed = 0;
    failed = 0;

    ALUResult = 0;
    ReadData = 0;
    PCPlus4 = 0;
    Immediate = 0;
    WritebackSel = 0;

    // TEST GROUP 1: Normal writeback selection

    run_test(15, 25, 104, 50,
        2'b00, 15, "Select ALU result");

    run_test(15, 25, 104, 50,
        2'b01, 25, "Select memory data");

    run_test(15, 25, 104, 50,
        2'b10, 104, "Select PC plus four");

    run_test(15, 25, 104, 50,
        2'b11, 50, "Select immediate");

    // TEST GROUP 2: Zero-value inputs

    run_test(0, 0, 0, 0,
        2'b00, 0, "ALU result zero");

    run_test(0, 0, 0, 0,
        2'b01, 0, "Memory data zero");

    run_test(0, 0, 0, 0,
        2'b10, 0, "PC plus four zero");

    run_test(0, 0, 0, 0,
        2'b11, 0, "Immediate zero");

    // TEST GROUP 3: Maximum unsigned values

    run_test(32'hFFFFFFFF, 0, 0, 0,
        2'b00, 32'hFFFFFFFF, "ALU maximum unsigned value");

    run_test(0, 32'hFFFFFFFF, 0, 0,
        2'b01, 32'hFFFFFFFF, "Memory maximum unsigned value");

    run_test(0, 0, 32'hFFFFFFFF, 0,
        2'b10, 32'hFFFFFFFF, "PC maximum unsigned value");

    run_test(0, 0, 0, 32'hFFFFFFFF,
        2'b11, 32'hFFFFFFFF, "Immediate maximum unsigned value");

    // TEST GROUP 4: Signed boundary bit patterns

    run_test(32'h7FFFFFFF, 0, 0, 0,
        2'b00, 32'h7FFFFFFF, "ALU maximum signed positive");

    run_test(0, 32'h80000000, 0, 0,
        2'b01, 32'h80000000, "Memory minimum signed negative");

    run_test(0, 0, 32'h7FFFFFFF, 0,
        2'b10, 32'h7FFFFFFF, "PC maximum signed positive");

    run_test(0, 0, 0, 32'h80000000,
        2'b11, 32'h80000000, "Immediate minimum signed negative");

    // TEST GROUP 5: Alternating bit patterns

    run_test(32'hAAAAAAAA, 0, 0, 0,
        2'b00, 32'hAAAAAAAA, "ALU alternating bits A");

    run_test(0, 32'h55555555, 0, 0,
        2'b01, 32'h55555555, "Memory alternating bits B");

    run_test(0, 0, 32'hAAAAAAAA, 0,
        2'b10, 32'hAAAAAAAA, "PC alternating bits A");

    run_test(0, 0, 0, 32'h55555555,
        2'b11, 32'h55555555, "Immediate alternating bits B");

    // TEST GROUP 6: Input changes with fixed selection

    WritebackSel = 2'b00;

    ALUResult = 10;
    #10;
    check_writeback(10, "ALU input initial value");

    ALUResult = 20;
    #10;
    check_writeback(20, "ALU input updated value");

    ALUResult = 32'hFFFFFFFF;
    #10;
    check_writeback(32'hFFFFFFFF, "ALU input maximum value");

    WritebackSel = 2'b01;

    ReadData = 30;
    #10;
    check_writeback(30, "Memory input initial value");

    ReadData = 40;
    #10;
    check_writeback(40, "Memory input updated value");

    WritebackSel = 2'b10;

    PCPlus4 = 100;
    #10;
    check_writeback(100, "PC input initial value");

    PCPlus4 = 200;
    #10;
    check_writeback(200, "PC input updated value");

    WritebackSel = 2'b11;

    Immediate = 300;
    #10;
    check_writeback(300, "Immediate input initial value");

    Immediate = 400;
    #10;
    check_writeback(400, "Immediate input updated value");

    // TEST GROUP 7: Selection changes with fixed inputs

    ALUResult = 11;
    ReadData = 22;
    PCPlus4 = 33;
    Immediate = 44;

    WritebackSel = 2'b00;
    #10;
    check_writeback(11, "Selection transition to ALU");

    WritebackSel = 2'b01;
    #10;
    check_writeback(22, "Selection transition to memory");

    WritebackSel = 2'b10;
    #10;
    check_writeback(33, "Selection transition to PC");

    WritebackSel = 2'b11;
    #10;
    check_writeback(44, "Selection transition to immediate");

    WritebackSel = 2'b00;
    #10;
    check_writeback(11, "Selection transition back to ALU");

    // TEST GROUP 8: Unknown selection handling
    // Case statement default branch must output zero.

    WritebackSel = 2'bx0;
    #10;
    check_writeback(32'b0, "Unknown selection x0 defaults to zero");

    WritebackSel = 2'b0x;
    #10;
    check_writeback(32'b0, "Unknown selection 0x defaults to zero");

    WritebackSel = 2'bxx;
    #10;
    check_writeback(32'b0, "Unknown selection xx defaults to zero");

    WritebackSel = 2'bz0;
    #10;
    check_writeback(32'b0, "High impedance selection z0 defaults to zero");

    WritebackSel = 2'b0z;
    #10;
    check_writeback(32'b0, "High impedance selection 0z defaults to zero");

    WritebackSel = 2'bzz;
    #10;
    check_writeback(32'b0, "High impedance selection zz defaults to zero");

    // TEST GROUP 9: Unknown and high-impedance data inputs
    // Selected data should propagate X and Z values.

    ALUResult = 32'hxxxxxxxx;
    WritebackSel = 2'b00;
    #10;
    check_writeback(32'hxxxxxxxx, "Selected ALU unknown data");

    ReadData = 32'hzzzzzzzz;
    WritebackSel = 2'b01;
    #10;
    check_writeback(32'hzzzzzzzz, "Selected memory high impedance data");

    PCPlus4 = 32'hxxxxxxxx;
    WritebackSel = 2'b10;
    #10;
    check_writeback(32'hxxxxxxxx, "Selected PC unknown data");

    Immediate = 32'hzzzzzzzz;
    WritebackSel = 2'b11;
    #10;
    check_writeback(32'hzzzzzzzz, "Selected immediate high impedance data");

    // TEST GROUP 10: Unselected unknown data isolation
    // Unknown values in unselected inputs must not affect output.

    ALUResult = 32'd100;
    ReadData = 32'hxxxxxxxx;
    PCPlus4 = 32'hzzzzzzzz;
    Immediate = 32'hxxxxxxxx;

    WritebackSel = 2'b00;
    #10;
    check_writeback(32'd100, "ALU selection ignores other unknown inputs");

    ReadData = 32'd200;
    WritebackSel = 2'b01;
    #10;
    check_writeback(32'd200, "Memory selection ignores other unknown inputs");

    PCPlus4 = 32'd300;
    WritebackSel = 2'b10;
    #10;
    check_writeback(32'd300, "PC selection ignores other unknown inputs");

    Immediate = 32'd400;
    WritebackSel = 2'b11;
    #10;
    check_writeback(32'd400, "Immediate selection ignores other unknown inputs");

    // FINAL RESULTS

    $display("");
    $display("========================================");
    $display("          WRITEBACK TEST RESULTS");
    $display("========================================");

    $display("Total tests : %0d", passed + failed);
    $display("Passed      : %0d", passed);
    $display("Failed      : %0d", failed);

    $display("========================================");

    if (failed == 0)
        $display("ALL WRITEBACK TESTS PASSED!");
    else
        $display("WRITEBACK TESTS FAILED!");

    $display("========================================");

    $finish;

end

endmodule
