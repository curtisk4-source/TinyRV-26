
module alu (
	input wire [31:0] input_a,
	input wire [31:0] input_b,

	input wire [3:0] alu_control,

	output reg [31:0] result,
	output wire zero
);

	wire is_sub;
	wire [31:0] arithmetic_result;
	wire [32:0] arithmetic_temp;

	assign is_sub = (alu_control == 4'b0001);

	assign arithmetic_temp =
		{1'b0, input_a} +
		{1'b0, (input_b ^ {32{is_sub}})} +
		is_sub;

	assign arithmetic_result = arithmetic_temp[31:0];

	always @(*) begin

		case (alu_control)

			// ADD
			4'b0000:
				result = arithmetic_result;

			// SUB
			4'b0001:
				result = arithmetic_result;

			// AND
			4'b0010:
				result = input_a & input_b;

			// OR
			4'b0011:
				result = input_a | input_b;

			// XOR
			4'b0100:
				result = input_a ^ input_b;

			// SHIFT LEFT
			4'b0101:
				result = input_a << input_b[4:0];

			// SHIFT RIGHT LOGICAL
			4'b0110:
				result = input_a >> input_b[4:0];

			// SHIFT RIGHT ARITHMETIC
			4'b0111:
				result = $signed(input_a) >>> input_b[4:0];

			// SET LESS THAN SIGNED
			4'b1000:
				result = ($signed(input_a) < $signed(input_b)) ? 32'd1 : 32'd0;

			// SET LESS THAN UNSIGNED
			4'b1001:
				result = (input_a < input_b) ? 32'd1 : 32'd0;

			default:
				result = 32'b0;

		endcase

	end

	assign zero = (result == 32'b0);

endmodule
