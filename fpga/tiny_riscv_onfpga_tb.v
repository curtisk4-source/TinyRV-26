`timescale 1ns/1ps

module tiny_riscv_onfpga_tb;

	// ==========================================
	// PARAMETERS
	// ==========================================

	localparam MAX_CYCLES        = 10000;
	localparam TRACE_CYCLES      = 10;
	localparam EXPECTED_PROGRAMS = 10;

	// ==========================================
	// TESTBENCH SIGNALS
	// ==========================================

	reg clk;
	reg reset;
	reg enable;
	reg load_pc;
	reg [31:0] start_pc;

	wire done;
	wire [31:0] result;

	integer cycle_count;
	integer total_pass;
	integer total_fail;

	// ==========================================
	// CPU INSTANCE
	// ==========================================

	tiny_riscv DUT (
		.clk(clk),
		.reset(reset),
		.enable(enable),
		.load_pc(load_pc),
		.start_pc(start_pc),
		.done(done),
		.result(result)
	);

	// ==========================================
	// CLOCK GENERATION (50 MHz)
	// ==========================================

	initial begin
		clk = 1'b0;
		forever #10 clk = ~clk;
	end

	// ==========================================
	// PROGRAM TEST TASK
	// ==========================================

	task run_program;

		input integer program_number;
		input [31:0] expected_result;

		integer cycles;
		integer debug_count;
		reg finished;
		reg prog_ok;
		reg [31:0] halted_pc;
		reg [31:0] halted_result;

		begin

			$display("");
			$display("================================");
			$display("Testing Program %0d", program_number);
			$display("================================");

			prog_ok     = 1'b1;
			cycle_count = 0;
			debug_count = 0;

			// ==================================
			// RESET CPU
			// ==================================

			@(negedge clk);

			reset    = 1'b1;
			enable   = 1'b0;
			load_pc  = 1'b0;
			start_pc = program_number * 32'h00001000;

			repeat (3) @(posedge clk);
			#1;

			if (done !== 1'b0) begin
				$display("ERROR: done not cleared after reset (done=%b)", done);
				prog_ok = 1'b0;
			end

			// ==================================
			// LOAD PROGRAM START ADDRESS
			// ==================================

			@(negedge clk);

			reset   = 1'b0;
			load_pc = 1'b1;
			enable  = 1'b0;

			@(posedge clk);
			#1;

			if (DUT.pc !== start_pc) begin
				$display("ERROR: PC failed to load start_pc (Expected=%h | Actual=%h)",
					start_pc, DUT.pc);
				prog_ok = 1'b0;
			end

			if (done !== 1'b0) begin
				$display("ERROR: done asserted prematurely during load_pc (done=%b)", done);
				prog_ok = 1'b0;
			end

			// ==================================
			// START EXECUTION
			// ==================================

			@(negedge clk);

			load_pc = 1'b0;
			enable  = 1'b1;

			$display("Starting PC: %h", start_pc);
			$display("CPU started");

			// ==================================
			// WAIT FOR EBREAK
			// ==================================

			finished = 1'b0;

			for (cycles = 0;
				cycles < MAX_CYCLES && !finished;
				cycles = cycles + 1) begin

				// Sample settled combinational state before the rising edge
				#1;

				if (debug_count < TRACE_CYCLES) begin
					$display(
						"  [Cycle %0d] PC=%h | INST=%h | ALU=%h | load_wait=%b",
						cycles,
						DUT.pc,
						DUT.instruction,
						DUT.alu_result,
						DUT.load_wait
					);
					debug_count = debug_count + 1;
				end

				if (DUT.instruction === 32'h00100073) begin
					$display("  [Cycle %0d] EBREAK DETECTED AT PC=%h", cycles, DUT.pc);
				end

				@(posedge clk);
				#1;

				if (done === 1'b1)
					finished = 1'b1;

			end

			cycle_count = cycles;

			// ==================================
			// VERIFY HALT PERSISTENCE & RESULT
			// ==================================

			if (finished) begin

				halted_pc     = DUT.pc;
				halted_result = result;

				// Keep enable asserted for 3 extra cycles to verify EBREAK freezes CPU
				repeat (3) begin
					@(posedge clk);
					#1;

					if (done !== 1'b1 || DUT.pc !== halted_pc || result !== halted_result) begin
						$display("ERROR: CPU state changed after halt (done=%b | PC=%h -> %h | result=%h -> %h)",
							done, halted_pc, DUT.pc, halted_result, result);
						prog_ok = 1'b0;
					end
				end

				@(negedge clk);
				enable = 1'b0;

				$display("--------------------------------");
				$display("CPU FINISHED");
				$display("--------------------------------");
				$display("Cycles executed : %0d", cycle_count);
				$display("Result (hex)    : %h", result);
				$display("Result (dec)    : %0d", result);
				$display("Expected (hex)  : %h", expected_result);
				$display("Expected (dec)  : %0d", expected_result);

				if (result !== expected_result) begin
					$display("MISMATCH: Final PC=%h | INST=%h | ALU=%h | load_wait=%b",
						DUT.pc, DUT.instruction, DUT.alu_result, DUT.load_wait);
					prog_ok = 1'b0;
				end

				if (prog_ok) begin
					$display("");
					$display("PROGRAM %0d: PASS", program_number);
					total_pass = total_pass + 1;
				end
				else begin
					$display("");
					$display("PROGRAM %0d: FAIL", program_number);
					total_fail = total_fail + 1;
				end

			end
			else begin

				@(negedge clk);
				enable = 1'b0;

				$display("--------------------------------");
				$display("PROGRAM %0d: TIMEOUT", program_number);
				$display("--------------------------------");
				$display("CPU did not execute EBREAK within %0d cycles.", MAX_CYCLES);
				$display("Starting PC : %h", start_pc);
				$display("Last PC     : %h", DUT.pc);
				$display("Last INST   : %h", DUT.instruction);
				$display("Last ALU    : %h", DUT.alu_result);
				$display("load_wait   : %b", DUT.load_wait);
				$display("Last Result : %h (%0d)", result, result);

				total_fail = total_fail + 1;

			end

		end

	endtask

	// ==========================================
	// MAIN TEST
	// ==========================================

	initial begin

		$dumpfile("tiny_riscv.vcd");
		$dumpvars(0, tiny_riscv_onfpga_tb);

		$display("");
		$display("********************************");
		$display("  TINY RISC-V AUTOMATED TEST");
		$display("********************************");

		// Initialize signals

		reset       = 1'b1;
		enable      = 1'b0;
		load_pc     = 1'b0;
		start_pc    = 32'b0;
		cycle_count = 0;
		total_pass  = 0;
		total_fail  = 0;

		// Initial reset

		repeat (3) @(posedge clk);

		// ======================================
		// DEBUG INSTRUCTION MEMORY
		// ======================================

		#1;

		$display("");
		$display("========== MEMORY DEBUG ==========");
		$display("IMEM[0]  (Prog 0 word 0) : %h", DUT.IMEM.memory[0]);
		$display("IMEM[1]  (Prog 0 word 1) : %h", DUT.IMEM.memory[1]);
		$display("IMEM[2]  (Prog 0 word 2) : %h", DUT.IMEM.memory[2]);
		$display("IMEM[15] (Prog 0 last)   : %h", DUT.IMEM.memory[15]);
		$display("IMEM[16] (Prog 1 word 0) : %h", DUT.IMEM.memory[16]);
		$display("IMEM[32] (Prog 2 word 0) : %h", DUT.IMEM.memory[32]);
		$display("==================================");

		// ======================================
		// RUN ALL 10 PROGRAMS
		// ======================================

		run_program(0, 32'd30);        // 0x0000001e - ADD, ADDI, LW, SW, EBREAK
		run_program(1, 32'd35);        // 0x00000023 - SUB
		run_program(2, 32'd43);        // 0x0000002b - SLLI, SRLI, SRAI, SLL, SRL, SRA
		run_program(3, 32'd100);       // 0x00000064 - Data memory SW/LW at 0x100
		run_program(4, 32'd1);         // 0x00000001 - BEQ (taken)
		run_program(5, 32'd55);        // 0x00000037 - BEQ (not-taken/taken), backward JAL
		run_program(6, 32'h000008e6);  // 2278       - AND, OR, XOR
		run_program(7, 32'h000000a5);  // 165        - ANDI, ORI, XORI
		run_program(8, 32'h00002ff8);  // 12280      - LUI, AUIPC, forward JAL
		run_program(9, 32'd4);         // 0x00000004 - SLT, SLTU, SLTI, SLTIU

		// ======================================
		// FINAL SUMMARY
		// ======================================

		$display("");
		$display("********************************");
		$display("       FINAL TEST SUMMARY");
		$display("********************************");

		$display("Programs tested : %0d (expected %0d)", total_pass + total_fail, EXPECTED_PROGRAMS);
		$display("Programs passed : %0d", total_pass);
		$display("Programs failed : %0d", total_fail);

		$display("--------------------------------");

		if (total_fail == 0 && total_pass == EXPECTED_PROGRAMS)
			$display("       ALL TESTS PASSED!");
		else
			$display("       SOME TESTS FAILED!");

		$display("********************************");

		$finish;

	end

endmodule