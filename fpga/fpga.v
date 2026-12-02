module fpga (
	input wire CLOCK_50,
	input wire [3:0] KEY,
	input wire [9:0] SW,

	output wire [6:0] HEX0,
	output wire [6:0] HEX1,
	output wire [6:0] HEX2,
	output wire [6:0] HEX3,
	output wire [6:0] HEX4,
	output wire [6:0] HEX5
);

	// ==========================================
	// RESET AND INPUTS
	// ==========================================

	wire clk;
	wire reset;
	wire key_start_raw;
	wire key_start;

	assign clk = CLOCK_50;
	assign reset = ~KEY[0];
	assign key_start_raw = ~KEY[1];

	debouncer #(
		.DEBOUNCE_CYCLES(500000)
	) START_DB (
		.clk(clk),
		.reset(reset),
		.button_in(key_start_raw),
		.button_out(key_start)
	);

	// ==========================================
	// PROGRAM CONTROLLER
	// ==========================================

	localparam IDLE = 2'b00;
	localparam LOAD = 2'b01;
	localparam RUN = 2'b10;
	localparam DONE = 2'b11;

	reg [1:0] state;

	reg [3:0] program_number;

	// ==========================================
	// CPU CONTROL SIGNALS
	// ==========================================

	reg cpu_reset;
	reg cpu_enable;
	reg cpu_load_pc;

	reg [31:0] start_pc;

	wire cpu_done;
	wire [31:0] cpu_result;

	// ==========================================
	// CPU INSTANCE
	// ==========================================

	tiny_riscv CPU (
		.clk(clk),
		.reset(cpu_reset),
		.enable(cpu_enable),
		.load_pc(cpu_load_pc),
		.start_pc(start_pc),
		.done(cpu_done),
		.result(cpu_result)
	);

	// ==========================================
	// RESULT MEMORY
	// ==========================================

	reg [31:0] results [0:9];

	integer i;

	// ==========================================
	// DISPLAY SELECTION
	// ==========================================

	reg [31:0] display_data;

	// ==========================================
	// START BUTTON EDGE DETECTION
	// ==========================================

	reg start_previous;
	wire start_pressed;

	assign start_pressed = key_start && !start_previous;

	always @(posedge clk or posedge reset) begin
		if (reset)
			start_previous <= 1'b0;
		else
			start_previous <= key_start;
	end

	// ==========================================
	// MAIN CONTROLLER
	// ==========================================

	always @(posedge clk or posedge reset) begin

		if (reset) begin

			state <= IDLE;

			cpu_reset <= 1'b1;
			cpu_enable <= 1'b0;
			cpu_load_pc <= 1'b0;

			program_number <= 4'd0;
			start_pc <= 32'd0;

			for (i = 0; i < 10; i = i + 1)
				results[i] <= 32'd0;

		end

		else begin

			case (state)

				// ==================================
				// IDLE
				// ==================================

				IDLE: begin

					cpu_reset <= 1'b1;
					cpu_enable <= 1'b0;
					cpu_load_pc <= 1'b0;

					if (start_pressed && SW[3:0] <= 4'd9) begin

						program_number <= SW[3:0];

						start_pc <= {16'b0, SW[3:0], 12'b0};

						state <= LOAD;

					end

				end

				// ==================================
				// LOAD
				// ==================================

				LOAD: begin

					cpu_reset <= 1'b0;
					cpu_enable <= 1'b0;
					cpu_load_pc <= 1'b1;

					state <= RUN;

				end

				// ==================================
				// RUN
				// ==================================

				RUN: begin

					cpu_reset <= 1'b0;
					cpu_enable <= 1'b1;
					cpu_load_pc <= 1'b0;

					if (cpu_done) begin

						results[program_number] <= cpu_result;

						cpu_enable <= 1'b0;

						state <= DONE;

					end

				end

				// ==================================
				// DONE
				// ==================================

				DONE: begin

					cpu_reset <= 1'b1;
					cpu_enable <= 1'b0;
					cpu_load_pc <= 1'b0;

					if (start_pressed && SW[3:0] <= 4'd9) begin

						program_number <= SW[3:0];

						start_pc <= {16'b0, SW[3:0], 12'b0};

						state <= LOAD;

					end

				end

				default: begin

					state <= IDLE;

					cpu_reset <= 1'b1;
					cpu_enable <= 1'b0;
					cpu_load_pc <= 1'b0;

				end

			endcase

		end

	end

	// ==========================================
	// DISPLAY SELECTION
	// ==========================================

	always @(*) begin

		display_data = results[program_number];

	end

	// ==========================================
	// DISPLAY OUTPUTS
	// ==========================================

	seven_segment_decoder DEC0 (.value(display_data[3:0]),   .segments(HEX0));
	seven_segment_decoder DEC1 (.value(display_data[7:4]),   .segments(HEX1));
	seven_segment_decoder DEC2 (.value(display_data[11:8]),  .segments(HEX2));
	seven_segment_decoder DEC3 (.value(display_data[15:12]), .segments(HEX3));
	seven_segment_decoder DEC4 (.value(display_data[19:16]), .segments(HEX4));
	seven_segment_decoder DEC5 (.value(display_data[23:20]), .segments(HEX5));

endmodule