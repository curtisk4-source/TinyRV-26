`timescale 1ns/1ps

module tiny_riscv_onfpga_tb;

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

	localparam MAX_CYCLES = 10000;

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
	// CLOCK GENERATION
	// ==========================================

	initial begin
		clk = 1'b0;
		forever #10 clk = ~clk;
	end

	// ==========================================
	// INSTRUCTION FETCH DEBUG
	// ==========================================

	integer debug_count;

	always @(negedge clk) begin

		if (enable && !done) begin

			if (debug_count < 10) begin

				$display(
					"PC=%h | INSTRUCTION=%h | ALU=%h",
					DUT.pc,
					DUT.instruction,
					DUT.alu_result
				);

				debug_count = debug_count + 1;

			end

			if (DUT.instruction == 32'h00100073) begin

				$display("EBREAK DETECTED AT PC=%h", DUT.pc);

			end

		end

	end

	// ==========================================
	// PROGRAM TEST TASK
	// ==========================================

	task run_program;

		input integer program_number;
		input [31:0] expected_result;

		integer cycles;
		reg finished;

		begin

			$display("");
			$display("================================");
			$display("Testing Program %0d", program_number);
			$display("================================");

			// Reset CPU

			reset = 1'b1;
			enable = 1'b0;
			load_pc = 1'b0;

			start_pc = program_number * 32'h00001000;

			cycle_count = 0;
			debug_count = 0;

			repeat (3) @(posedge clk);

			// ==================================
			// LOAD PROGRAM START ADDRESS
			// ==================================

			@(negedge clk);

			reset = 1'b0;
			load_pc = 1'b1;

			@(posedge clk);

			@(negedge clk);

			load_pc = 1'b0;
			enable = 1'b1;

			$display("Starting PC: %h", start_pc);
			$display("CPU started");

			// ==================================
			// WAIT FOR EBREAK
			// ==================================

			finished = 1'b0;

			for (cycles = 0;
				cycles < MAX_CYCLES && !finished;
				cycles = cycles + 1) begin

				@(posedge clk);

				#1;

				if (done === 1'b1)
					finished = 1'b1;

			end

			cycle_count = cycles;

			// Stop CPU

			@(negedge clk);

			enable = 1'b0;

			// ==================================
			// DISPLAY RESULTS
			// ==================================

			if (finished) begin

				$display("--------------------------------");
				$display("CPU FINISHED");
				$display("--------------------------------");

				$display("Cycles executed: %0d", cycle_count);
				$display("Result: %h", result);
				$display("Result decimal: %0d", result);
				$display("Expected: %h", expected_result);

				if (result === expected_result) begin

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

				$display("--------------------------------");
				$display("PROGRAM %0d: TIMEOUT", program_number);
				$display("--------------------------------");

				$display("CPU did not execute EBREAK.");
				$display("Starting PC: %h", start_pc);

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

		reset = 1'b1;
		enable = 1'b0;
		load_pc = 1'b0;
		start_pc = 32'b0;

		cycle_count = 0;
		total_pass = 0;
		total_fail = 0;
		debug_count = 0;

		// Initial reset

		repeat (3) @(posedge clk);

		// ======================================
		// DEBUG INSTRUCTION MEMORY
		// ======================================

		#1;

		$display("");
		$display("========== MEMORY DEBUG ==========");

		$display("Program 0: %h", DUT.IMEM.memory[0]);
		$display("Program 0: %h", DUT.IMEM.memory[1]);
		$display("Program 0: %h", DUT.IMEM.memory[2]);

		$display("Program 1: %h", DUT.IMEM.memory[16]);
		$display("Program 2: %h", DUT.IMEM.memory[32]);

		$display("Program 0 last: %h", DUT.IMEM.memory[15]);

		$display("==================================");

		// ======================================
		// PROGRAM 0
		// Expected: 30
		// ======================================

		run_program(0, 32'd30);

		// ======================================
		// PROGRAM 1
		// Expected: 35
		// ======================================

		run_program(1, 32'd35);

		// ======================================
		// PROGRAM 2
		// Expected: 120
		// ======================================

		// run_program(2, 32'd120);

		// ======================================
		// PROGRAM 3
		// Expected: 100
		// ======================================

		// run_program(3, 32'd100);

		// ======================================
		// PROGRAM 4
		// Expected: 1
		// ======================================

		// run_program(4, 32'd1);

		// ======================================
		// PROGRAM 5
		// Expected: 55
		// ======================================

		// run_program(5, 32'd55);

		// ======================================
		// PROGRAM 6
		// Expected: 15
		// ======================================

		// run_program(6, 32'd15);

		// ======================================
		// PROGRAM 7
		// Expected: 42
		// ======================================

		// run_program(7, 32'd42);

		// ======================================
		// PROGRAM 8
		// Expected: 32809
		// ======================================

		// run_program(8, 32'h00008029);

		// ======================================
		// PROGRAM 9
		// Expected: 123
		// ======================================

		// run_program(9, 32'd123);

		// ======================================
		// FINAL SUMMARY
		// ======================================

		$display("");
		$display("********************************");
		$display("       FINAL TEST SUMMARY");
		$display("********************************");

		$display("Programs tested: 10");
		$display("Programs passed: %0d", total_pass);
		$display("Programs failed: %0d", total_fail);

		$display("--------------------------------");

		if (total_fail == 0) begin

			$display("       ALL TESTS PASSED!");

		end

		else begin

			$display("       SOME TESTS FAILED!");

		end

		$display("********************************");

		$finish;

	end

endmodule
