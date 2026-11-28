`timescale 1ns/1ps

module instruction_memory_tb;

reg [31:0] pc;
wire [31:0] instruction;

integer passed;
integer failed;
integer i;

// Device under test
instruction_memory uut (
	.pc(pc),
	.instruction(instruction)
);

// Compare the instruction output against the expected value.
task check_instruction;
	input [31:0] expected;
	input [255:0] test_name;

	begin
		if (instruction === expected) begin
			$display("PASS: %0s | PC: %h | Instruction: %h",
				test_name, pc, instruction);
			passed = passed + 1;
		end
		else begin
			$display("FAIL: %0s | PC: %h", test_name, pc);
			$display("Expected: %h | Actual: %h",
				expected, instruction);
			failed = failed + 1;
		end
	end
endtask

// Read an instruction from a specified address.
task read_instruction;
	input [31:0] address;
	input [31:0] expected;
	input [255:0] test_name;

	begin
		pc = address;
		#1;
		check_instruction(expected, test_name);
	end
endtask

// Verify an entire program region
task verify_program;
	input [3:0] prog_num;
	input integer base_idx;
	input integer length;
	integer k;
	begin
		for (k = 0; k < length; k = k + 1) begin
			pc = {16'h0000, prog_num, 12'h000} + (k * 4);
			#1;
			if (instruction === uut.memory[base_idx + k]) begin
				passed = passed + 1;
			end
			else begin
				$display("FAIL: Program %0d offset %0d (PC=%h)", prog_num, k, pc);
				$display("Expected: %h | Actual: %h", uut.memory[base_idx + k], instruction);
				failed = failed + 1;
			end
		end
	end
endtask

initial begin
	$dumpfile("instruction_memory.vcd");
	$dumpvars(0, instruction_memory_tb);

	passed = 0;
	failed = 0;
	pc = 0;

	#1;

	// --------------------------------------------------
	// TEST GROUP 1: Actual program initialization
	// --------------------------------------------------

	read_instruction(32'h00000000, uut.memory[0], "First instruction of program0");
	read_instruction(32'h00000004, uut.memory[1], "Second instruction of program0");
	read_instruction(32'h00000008, uut.memory[2], "Third instruction of program0");

	// --------------------------------------------------
	// TEST GROUP 2: Correct word-address indexing
	// --------------------------------------------------

	read_instruction(32'h00000000, uut.memory[0], "Word address zero");
	read_instruction(32'h00000004, uut.memory[1], "Word address one");
	read_instruction(32'h00000008, uut.memory[2], "Word address two");
	read_instruction(32'h0000000C, uut.memory[3], "Word address three");
	read_instruction(32'h00000010, uut.memory[4], "Word address four");

	// --------------------------------------------------
	// TEST GROUP 3: Unaligned address handling
	// --------------------------------------------------

	read_instruction(32'h00000000, uut.memory[0], "Aligned address zero");
	read_instruction(32'h00000001, uut.memory[0], "Unaligned address ending in 01");
	read_instruction(32'h00000002, uut.memory[0], "Unaligned address ending in 10");
	read_instruction(32'h00000003, uut.memory[0], "Unaligned address ending in 11");
	read_instruction(32'h00000005, uut.memory[1], "Unaligned address maps to word one");
	read_instruction(32'h0000000A, uut.memory[2], "Unaligned address maps to word two");

	// --------------------------------------------------
	// TEST GROUP 4: Combinational address updates
	// --------------------------------------------------

	pc = 32'h00000000; #1; check_instruction(uut.memory[0], "Initial address selection");
	pc = 32'h00000004; #1; check_instruction(uut.memory[1], "First address transition");
	pc = 32'h00000008; #1; check_instruction(uut.memory[2], "Second address transition");
	pc = 32'h0000000C; #1; check_instruction(uut.memory[3], "Third address transition");
	pc = 32'h00000000; #1; check_instruction(uut.memory[0], "Return to initial address");

	// --------------------------------------------------
	// TEST GROUP 5: Compact program region boundaries
	// --------------------------------------------------

	read_instruction(32'h00000000, uut.memory[0],   "Program0 starting address");
	read_instruction(32'h00001000, uut.memory[16],  "Program1 starting address");
	read_instruction(32'h00002000, uut.memory[32],  "Program2 starting address");
	read_instruction(32'h00003000, uut.memory[47],  "Program3 starting address");
	read_instruction(32'h00004000, uut.memory[63],  "Program4 starting address");
	read_instruction(32'h00005000, uut.memory[75],  "Program5 starting address");
	read_instruction(32'h00006000, uut.memory[88],  "Program6 starting address");
	read_instruction(32'h00007000, uut.memory[114], "Program7 starting address");
	read_instruction(32'h00008000, uut.memory[124], "Program8 starting address");
	read_instruction(32'h00009000, uut.memory[133], "Program9 starting address");

	// --------------------------------------------------
	// TEST GROUP 6: Upper PC bits ignored
	// --------------------------------------------------

	read_instruction(32'h00000000, uut.memory[0], "Base PC address");
	read_instruction(32'h00010000, uut.memory[0], "Upper PC bits ignored");
	read_instruction(32'h12340000, uut.memory[0], "Large upper PC bits ignored");

	// --------------------------------------------------
	// TEST GROUP 7: Sequential memory verification (Program 0)
	// --------------------------------------------------

	for (i = 0; i < 16; i = i + 1) begin
		read_instruction(i * 4, uut.memory[i], "Sequential program0 instruction");
	end

	// --------------------------------------------------
	// TEST GROUP 8: Out-of-range addresses
	// --------------------------------------------------

	read_instruction(32'h00000040, 32'h00000000, "Past end of program0 returns zero");
	read_instruction(32'h0000A000, 32'h00000000, "First out-of-range program number");
	read_instruction(32'h0000A004, 32'h00000000, "Second out-of-range word address");
	read_instruction(32'hFFFFFFFF, 32'h00000000, "Maximum unsigned PC address");

	// --------------------------------------------------
	// TEST GROUP 9: Verify all 159 compact instructions
	// --------------------------------------------------

	verify_program(4'd0,   0, 16);
	verify_program(4'd1,  16, 16);
	verify_program(4'd2,  32, 15);
	verify_program(4'd3,  47, 16);
	verify_program(4'd4,  63, 12);
	verify_program(4'd5,  75, 13);
	verify_program(4'd6,  88, 26);
	verify_program(4'd7, 114, 10);
	verify_program(4'd8, 124,  9);
	verify_program(4'd9, 133, 26);

	$display("Completed verification of all 159 compact instructions.");

	// --------------------------------------------------
	// FINAL RESULTS
	// --------------------------------------------------

	$display("");
	$display("========================================");
	$display("       INSTRUCTION MEMORY TEST RESULTS");
	$display("========================================");
	$display("Total tests : %0d", passed + failed);
	$display("Passed      : %0d", passed);
	$display("Failed      : %0d", failed);
	$display("========================================");

	if (failed == 0)
		$display("ALL INSTRUCTION MEMORY TESTS PASSED!");
	else
		$display("INSTRUCTION MEMORY TESTS FAILED!");

	$display("========================================");

	$finish;
end

endmodule