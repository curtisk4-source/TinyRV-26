`timescale 1ns/1ps

module data_memory_tb;

reg clk;
reg reset;
reg enable;

reg MemRead;
reg MemWrite;

reg [31:0] Address;
reg [31:0] WriteData;

wire [31:0] ReadData;

integer passed;
integer failed;

// Device under test
data_memory uut (
    .clk(clk),
    .reset(reset),
    .enable(enable),
    .MemRead(MemRead),
    .MemWrite(MemWrite),
    .Address(Address),
    .WriteData(WriteData),
    .ReadData(ReadData)
);

// Generate a 10 ns clock period
always #5 clk = ~clk;

// Compare memory output against expected value
task check_read;
    input [31:0] expected;
    input [255:0] test_name;

    begin
        if (ReadData === expected) begin
            $display("PASS: %0s | Expected: %h | Actual: %h",
                test_name, expected, ReadData);
            passed = passed + 1;
        end
        else begin
            $display("FAIL: %0s | Expected: %h | Actual: %h",
                test_name, expected, ReadData);
            failed = failed + 1;
        end
    end
endtask

// Write a value to memory on the active clock edge
task write_memory;
    input [31:0] address;
    input [31:0] data;

    begin
        @(negedge clk);

        Address = address;
        WriteData = data;
        enable = 1'b1;
        MemRead = 1'b0;
        MemWrite = 1'b1;

        @(posedge clk);
        #1;

        MemWrite = 1'b0;
    end
endtask

// Synchronous read: latch on posedge clk, then verify
task read_memory;
    input [31:0] address;
    input [31:0] expected;
    input [255:0] test_name;

    begin
        @(negedge clk);

        Address = address;
        enable = 1'b1;
        MemRead = 1'b1;
        MemWrite = 1'b0;

        @(posedge clk);
        #1;

        check_read(expected, test_name);
    end
endtask

initial begin

    $dumpfile("data_memory.vcd");
    $dumpvars(0, data_memory_tb);

    clk = 0;
    reset = 0;
    enable = 0;

    MemRead = 0;
    MemWrite = 0;

    Address = 0;
    WriteData = 0;

    passed = 0;
    failed = 0;

    // --------------------------------------------------
    // TEST GROUP 1: Initial reset forces ReadData to 0
    // --------------------------------------------------

    @(negedge clk);
    reset = 1'b1;
    enable = 1'b1;
    MemRead = 1'b1;

    @(posedge clk);
    #1;

    check_read(32'd0, "Reset forces ReadData to zero");

    reset = 1'b0;
    MemRead = 1'b0;

    // --------------------------------------------------
    // TEST GROUP 2: Basic memory operations
    // --------------------------------------------------

    write_memory(32'h00000000, 32'd10);
    read_memory(32'h00000000, 32'd10, "Write and read address zero");

    write_memory(32'h00000004, 32'd25);
    read_memory(32'h00000004, 32'd25, "Write and read address four");

    write_memory(32'h00000008, 32'd50);
    read_memory(32'h00000008, 32'd50, "Write and read address eight");

    // --------------------------------------------------
    // TEST GROUP 3: Independent memory locations
    // --------------------------------------------------

    read_memory(32'h00000000, 32'd10, "Verify first location retention");
    read_memory(32'h00000004, 32'd25, "Verify second location retention");
    read_memory(32'h00000008, 32'd50, "Verify third location retention");

    // --------------------------------------------------
    // TEST GROUP 4: Overwriting existing data
    // --------------------------------------------------

    write_memory(32'h00000000, 32'd100);
    read_memory(32'h00000000, 32'd100, "Overwrite existing memory data");

    write_memory(32'h00000000, 32'd200);
    read_memory(32'h00000000, 32'd200, "Repeated memory overwrite");

    // --------------------------------------------------
    // TEST GROUP 5: Boundary data values
    // --------------------------------------------------

    write_memory(32'h00000010, 32'h00000000);
    read_memory(32'h00000010, 32'h00000000, "Minimum unsigned data");

    write_memory(32'h00000014, 32'hFFFFFFFF);
    read_memory(32'h00000014, 32'hFFFFFFFF, "Maximum unsigned data");

    write_memory(32'h00000018, 32'h7FFFFFFF);
    read_memory(32'h00000018, 32'h7FFFFFFF, "Maximum signed positive data");

    write_memory(32'h0000001C, 32'h80000000);
    read_memory(32'h0000001C, 32'h80000000, "Minimum signed negative data");

    write_memory(32'h00000020, 32'hAAAAAAAA);
    read_memory(32'h00000020, 32'hAAAAAAAA, "Alternating bit pattern A");

    write_memory(32'h00000024, 32'h55555555);
    read_memory(32'h00000024, 32'h55555555, "Alternating bit pattern B");

    // --------------------------------------------------
    // TEST GROUP 6: Enable disabled during write
    // --------------------------------------------------

    @(negedge clk);
    Address = 32'h00000004;
    WriteData = 32'hFFFFFFFF;
    enable = 1'b0;
    MemRead = 1'b0;
    MemWrite = 1'b1;

    @(posedge clk);
    #1;
    MemWrite = 1'b0;

    read_memory(32'h00000004, 32'd25, "Disabled enable prevents memory write");

    // --------------------------------------------------
    // TEST GROUP 7: MemWrite disabled
    // --------------------------------------------------

    @(negedge clk);
    Address = 32'h00000004;
    WriteData = 32'hFFFFFFFF;
    enable = 1'b1;
    MemRead = 1'b0;
    MemWrite = 1'b0;

    @(posedge clk);
    #1;

    read_memory(32'h00000004, 32'd25, "Disabled MemWrite preserves existing data");

    // --------------------------------------------------
    // TEST GROUP 8: Enable disabled during read
    // --------------------------------------------------

    @(negedge clk);
    Address = 32'h00000004;
    enable = 1'b0;
    MemRead = 1'b1;
    MemWrite = 1'b0;

    @(posedge clk);
    #1;

    check_read(32'd0, "Disabled enable returns zero");

    // --------------------------------------------------
    // TEST GROUP 9: MemRead disabled
    // --------------------------------------------------

    @(negedge clk);
    Address = 32'h00000004;
    enable = 1'b1;
    MemRead = 1'b0;
    MemWrite = 1'b0;

    @(posedge clk);
    #1;

    check_read(32'd0, "Disabled MemRead returns zero");

    // --------------------------------------------------
    // TEST GROUP 10: Write with read disabled
    // --------------------------------------------------

    write_memory(32'h00000028, 32'd750);
    read_memory(32'h00000028, 32'd750, "Write operation with read disabled");

    // --------------------------------------------------
    // TEST GROUP 11: Consecutive memory accesses
    // --------------------------------------------------

    write_memory(32'h0000002C, 32'd111);
    write_memory(32'h00000030, 32'd222);
    write_memory(32'h00000034, 32'd333);

    read_memory(32'h0000002C, 32'd111, "First consecutive memory write");
    read_memory(32'h00000030, 32'd222, "Second consecutive memory write");
    read_memory(32'h00000034, 32'd333, "Third consecutive memory write");

    // --------------------------------------------------
    // TEST GROUP 12: Simultaneous read and write (read-before-write)
    // --------------------------------------------------

    @(negedge clk);
    Address = 32'h00000000;
    WriteData = 32'd999;
    enable = 1'b1;
    MemRead = 1'b1;
    MemWrite = 1'b1;

    @(posedge clk);
    #1;

    // Synchronous M10K RAM outputs old data (200) on the write edge
    check_read(32'd200, "Simultaneous read and write returns old data");

    MemWrite = 1'b0;
    read_memory(32'h00000000, 32'd999, "Verify simultaneous write result");

    // --------------------------------------------------
    // TEST GROUP 13: Word addressing
    // --------------------------------------------------

    write_memory(32'h00000040, 32'd1234);

    read_memory(32'h00000040, 32'd1234, "Aligned word address");
    read_memory(32'h00000041, 32'd1234, "Unaligned address ending in 01");
    read_memory(32'h00000042, 32'd1234, "Unaligned address ending in 10");
    read_memory(32'h00000043, 32'd1234, "Unaligned address ending in 11");

    // --------------------------------------------------
    // TEST GROUP 14: Upper address bits ignored
    // --------------------------------------------------

    read_memory(32'h00000040, 32'd1234, "Original memory address");
    read_memory(32'h00010040, 32'd1234, "Upper address bits ignored");
    read_memory(32'h12340040, 32'd1234, "Large upper address bits ignored");

    // --------------------------------------------------
    // TEST GROUP 15: Memory boundary addresses
    // --------------------------------------------------

    write_memory(32'h00000000, 32'd1111);
    read_memory(32'h00000000, 32'd1111, "First valid memory location");

    write_memory(32'h000027FC, 32'd2222);
    read_memory(32'h000027FC, 32'd2222, "Last valid memory location");

    // --------------------------------------------------
    // TEST GROUP 16: Out-of-range memory addresses
    // --------------------------------------------------

    read_memory(32'h00002800, 32'd0, "First out-of-range memory address");
    read_memory(32'h00002804, 32'd0, "Second out-of-range memory address");
    read_memory(32'hFFFFFFFF, 32'd0, "Maximum unsigned address returns zero");

    write_memory(32'h00002800, 32'hFFFFFFFF);
    read_memory(32'h00002800, 32'd0, "Out-of-range write is ignored");

    // --------------------------------------------------
    // TEST GROUP 17: Reset output gating & write priority
    // --------------------------------------------------

    @(negedge clk);
    reset = 1'b1;
    enable = 1'b1;
    MemRead = 1'b1;
    MemWrite = 1'b1;
    Address = 32'h00000000;
    WriteData = 32'hFFFFFFFF;

    @(posedge clk);
    #1;

    check_read(32'd0, "Reset forces ReadData to zero during operation");

    reset = 1'b0;
    MemWrite = 1'b0;

    // M10K RAM preserves contents; reset blocked the overwrite
    read_memory(32'h00000000, 32'd1111, "Reset takes priority over memory write");

    // --------------------------------------------------
    // FINAL RESULTS
    // --------------------------------------------------

    $display("");
    $display("========================================");
    $display("          DATA MEMORY TEST RESULTS");
    $display("========================================");
    $display("Total tests : %0d", passed + failed);
    $display("Passed      : %0d", passed);
    $display("Failed      : %0d", failed);
    $display("========================================");

    if (failed == 0)
        $display("ALL DATA MEMORY TESTS PASSED!");
    else
        $display("DATA MEMORY TESTS FAILED!");

    $display("========================================");

    $finish;

end

endmodule