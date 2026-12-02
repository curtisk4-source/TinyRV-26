`timescale 1ns/1ps

module register_file_tb;

reg clk;
reg reset;
reg enable;

reg [4:0] rs1;
reg [4:0] rs2;
reg [4:0] rd;

reg [31:0] write_data;
reg reg_write;

wire [31:0] read_data1;
wire [31:0] read_data2;
wire [31:0] read_a0;

integer passed;
integer failed;
integer i;

// Device under test
register_file uut (
    .clk(clk),
    .reset(reset),
    .enable(enable),
    .rs1(rs1),
    .rs2(rs2),
    .rd(rd),
    .write_data(write_data),
    .reg_write(reg_write),
    .read_data1(read_data1),
    .read_data2(read_data2),
    .read_a0(read_a0)
);

// Generate 10 ns clock period
always #5 clk = ~clk;

// Compare both read ports and a0 output
task check_read;
    input [31:0] expected1;
    input [31:0] expected2;
    input [31:0] expected_a0;
    input [255:0] test_name;

    begin
        if (
            (read_data1 === expected1) &&
            (read_data2 === expected2) &&
            (read_a0 === expected_a0)
        ) begin
            $display("PASS: %0s", test_name);
            passed = passed + 1;
        end
        else begin
            $display("FAIL: %0s", test_name);

            $display("Expected read 1: %h | Actual: %h",
                expected1, read_data1);

            $display("Expected read 2: %h | Actual: %h",
                expected2, read_data2);

            $display("Expected a0: %h | Actual: %h",
                expected_a0, read_a0);

            failed = failed + 1;
        end
    end
endtask

// Write a value to a register
task write_register;
    input [4:0] address;
    input [31:0] value;

    begin
        @(negedge clk);

        rd = address;
        write_data = value;
        reg_write = 1'b1;
        enable = 1'b1;

        @(posedge clk);
        #1;

        reg_write = 1'b0;
    end
endtask

initial begin

    $dumpfile("register_file.vcd");
    $dumpvars(0, register_file_tb);

    passed = 0;
    failed = 0;

    clk = 0;
    reset = 0;
    enable = 0;

    rs1 = 0;
    rs2 = 0;
    rd = 0;

    write_data = 0;
    reg_write = 0;

    // --------------------------------------------------
    // TEST GROUP 1: Reset initialization
    // --------------------------------------------------

    @(negedge clk);
    reset = 1'b1;

    @(posedge clk);
    #1;

    reset = 1'b0;

    rs1 = 5'd1;
    rs2 = 5'd2;
    #1;

    check_read(32'd0, 32'h000003FC, 32'd0,
        "Reset initializes registers and stack pointer");

    // Check additional registers after reset
    rs1 = 5'd31;
    rs2 = 5'd15;
    #1;

    check_read(32'd0, 32'd0, 32'd0,
        "Reset initializes other registers to zero");

    // --------------------------------------------------
    // TEST GROUP 2: Register x0
    // --------------------------------------------------

    write_register(5'd0, 32'd100);

    rs1 = 5'd0;
    rs2 = 5'd0;
    #1;

    check_read(32'd0, 32'd0, 32'd0,
        "x0 remains zero after write attempt");

    // --------------------------------------------------
    // TEST GROUP 3: Basic register writes and reads
    // --------------------------------------------------

    write_register(5'd1, 32'd10);
    write_register(5'd2, 32'd20);
    write_register(5'd3, 32'd30);

    rs1 = 5'd1;
    rs2 = 5'd2;
    #1;

    check_read(32'd10, 32'd20, 32'd0,
        "Read x1 and x2");

    rs1 = 5'd3;
    rs2 = 5'd1;
    #1;

    check_read(32'd30, 32'd10, 32'd0,
        "Read x3 and x1");

    // --------------------------------------------------
    // TEST GROUP 4: Register boundary addresses
    // --------------------------------------------------
	 
    write_register(5'd31, 32'hFFFFFFFF);

    rs1 = 5'd31;
    rs2 = 5'd0;
    #1;

    check_read(32'hFFFFFFFF, 32'd0, 32'd0,
        "Read x31 and x0");

    write_register(5'd1, 32'h80000000);

    rs1 = 5'd1;
    rs2 = 5'd31;
    #1;

    check_read(32'h80000000, 32'hFFFFFFFF, 32'd0,
        "Read signed boundary values");

    // --------------------------------------------------
    // TEST GROUP 5: All registers
    // --------------------------------------------------

    for (i = 1; i < 32; i = i + 1)
        write_register(i, i * 100);

    for (i = 1; i < 32; i = i + 1) begin

        rs1 = i;
        rs2 = i;
        #1;

        if (i == 10)
            check_read(i * 100, i * 100, i * 100,
                "Register x10 and a0 verification");
        else
            check_read(i * 100, i * 100, 32'd1000,
                "Register write/read verification");

    end

    // --------------------------------------------------
    // TEST GROUP 6: Disabled write
    // --------------------------------------------------

    @(negedge clk);

    rd = 5'd5;
    write_data = 32'd999;
    reg_write = 1'b1;
    enable = 1'b0;

    @(posedge clk);
    #1;

    reg_write = 1'b0;
    enable = 1'b1;

    rs1 = 5'd5;
    rs2 = 5'd5;
    #1;

    check_read(32'd500, 32'd500, 32'd1000,
        "Disabled enable prevents register write");

    // --------------------------------------------------
    // TEST GROUP 7: Disabled register write control
    // --------------------------------------------------

    @(negedge clk);

    rd = 5'd6;
    write_data = 32'd999;
    reg_write = 1'b0;
    enable = 1'b1;

    @(posedge clk);
    #1;

    rs1 = 5'd6;
    rs2 = 5'd6;
    #1;

    check_read(32'd600, 32'd600, 32'd1000,
        "Disabled reg_write prevents register write");

    // --------------------------------------------------
    // TEST GROUP 8: Repeated writes
    // --------------------------------------------------

    write_register(5'd10, 32'd100);
    write_register(5'd10, 32'd200);
    write_register(5'd10, 32'd300);

    rs1 = 5'd10;
    rs2 = 5'd10;
    #1;

    check_read(32'd300, 32'd300, 32'd300,
        "Repeated writes update register x10 and a0");

    // --------------------------------------------------
    // TEST GROUP 9: Independent read ports
    // --------------------------------------------------

    rs1 = 5'd1;
	 rs2 = 5'd31;
    #1;

    check_read(32'd100, 32'd3100, 32'd300,
		"Independent simultaneous reads");

    // --------------------------------------------------
    // TEST GROUP 10: Reset after register writes
    // --------------------------------------------------

    @(negedge clk);
    reset = 1'b1;

    @(posedge clk);
    #1;

    reset = 1'b0;

    rs1 = 5'd1;
    rs2 = 5'd10;
    #1;

    check_read(32'd0, 32'd0, 32'd0,
        "Reset clears registers and a0");

    rs1 = 5'd2;
    rs2 = 5'd31;
    #1;

    check_read(32'h000003FC, 32'd0, 32'd0,
        "Reset restores stack pointer x2");

    // --------------------------------------------------
    // TEST GROUP 11: Enable and reset priority
    // --------------------------------------------------

    @(negedge clk);

    reset = 1'b1;
    enable = 1'b1;
    reg_write = 1'b1;

    rd = 5'd10;
    write_data = 32'd999;

    @(posedge clk);
    #1;

    reset = 1'b0;
    reg_write = 1'b0;

    rs1 = 5'd10;
    rs2 = 5'd2;
    #1;

    check_read(32'd0, 32'h000003FC, 32'd0,
        "Reset takes priority over register write");

    // --------------------------------------------------
    // FINAL RESULTS
    // --------------------------------------------------

    $display("");
    $display("========================================");
    $display("         REGISTER FILE TEST RESULTS");
    $display("========================================");

    $display("Total tests : %0d", passed + failed);
    $display("Passed      : %0d", passed);
    $display("Failed      : %0d", failed);

    $display("========================================");

    if (failed == 0)
        $display("ALL REGISTER FILE TESTS PASSED!");
    else
        $display("REGISTER FILE TESTS FAILED!");

    $display("========================================");

    $finish;

end

endmodule