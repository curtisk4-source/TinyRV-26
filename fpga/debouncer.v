module debouncer #(
	parameter integer DEBOUNCE_CYCLES = 500000 // 10 ms at 50 MHz
) (
	input wire clk,
	input wire reset,
	input wire button_in,
	output reg button_out
);

	// 2-stage synchronizer for metastability protection
	reg sync_0;
	reg sync_1;

	reg [19:0] counter;

	always @(posedge clk or posedge reset) begin

		if (reset) begin

			sync_0     <= 1'b0;
			sync_1     <= 1'b0;
			counter    <= 20'd0;
			button_out <= 1'b0;

		end

		else begin

			sync_0 <= button_in;
			sync_1 <= sync_0;

			if (sync_1 == button_out) begin

				counter <= 20'd0;

			end

			else begin

				if (counter == DEBOUNCE_CYCLES - 1) begin

					button_out <= sync_1;
					counter    <= 20'd0;

				end

				else begin

					counter <= counter + 20'd1;

				end

			end

		end

	end

endmodule