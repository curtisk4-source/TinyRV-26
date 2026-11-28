module program_counter (
	input wire clk,
	input wire reset,
	input wire enable,
	input wire load_pc,
	input wire [31:0] start_pc,
	input wire [31:0] next_pc,
	output reg [31:0] pc
);

	always @(posedge clk) begin

		if (reset)
			pc <= start_pc;

		else if (load_pc)
			pc <= start_pc;

		else if (enable)
			pc <= next_pc;

	end

endmodule