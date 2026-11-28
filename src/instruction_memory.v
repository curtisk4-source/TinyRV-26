module instruction_memory (
    input wire [31:0] pc,
    output reg [31:0] instruction
);

    // 256-word power-of-2 ROM storage
    reg [31:0] memory [0:255];

    wire [3:0] program_number;
    wire [9:0] program_offset;

    reg [7:0] compact_address;
    reg valid_address;

    integer i;

    assign program_number = pc[15:12];
    assign program_offset = pc[11:2];

    // Zero-initialize all 256 words, then load program files
    initial begin
        for (i = 0; i < 256; i = i + 1) begin
            memory[i] = 32'b0;
        end

        $readmemh("../software/program0.mem", memory, 0, 15);
        $readmemh("../software/program1.mem", memory, 16, 31);
        $readmemh("../software/program2.mem", memory, 32, 46);
        $readmemh("../software/program3.mem", memory, 47, 62);
        $readmemh("../software/program4.mem", memory, 63, 74);
        $readmemh("../software/program5.mem", memory, 75, 87);
        $readmemh("../software/program6.mem", memory, 88, 113);
        $readmemh("../software/program7.mem", memory, 114, 123);
        $readmemh("../software/program8.mem", memory, 124, 132);
        $readmemh("../software/program9.mem", memory, 133, 158);
    end

    // Address translation
    always @(*) begin
        compact_address = 8'd0;
        valid_address   = 1'b0;

        case (program_number)
            4'd0: if (program_offset < 10'd16) begin
                compact_address = program_offset[7:0];
                valid_address   = 1'b1;
            end

            4'd1: if (program_offset < 10'd16) begin
                compact_address = 8'd16 + program_offset[7:0];
                valid_address   = 1'b1;
            end

            4'd2: if (program_offset < 10'd15) begin
                compact_address = 8'd32 + program_offset[7:0];
                valid_address   = 1'b1;
            end

            4'd3: if (program_offset < 10'd16) begin
                compact_address = 8'd47 + program_offset[7:0];
                valid_address   = 1'b1;
            end

            4'd4: if (program_offset < 10'd12) begin
                compact_address = 8'd63 + program_offset[7:0];
                valid_address   = 1'b1;
            end

            4'd5: if (program_offset < 10'd13) begin
                compact_address = 8'd75 + program_offset[7:0];
                valid_address   = 1'b1;
            end

            4'd6: if (program_offset < 10'd26) begin
                compact_address = 8'd88 + program_offset[7:0];
                valid_address   = 1'b1;
            end

            4'd7: if (program_offset < 10'd10) begin
                compact_address = 8'd114 + program_offset[7:0];
                valid_address   = 1'b1;
            end

            4'd8: if (program_offset < 10'd9) begin
                compact_address = 8'd124 + program_offset[7:0];
                valid_address   = 1'b1;
            end

            4'd9: if (program_offset < 10'd26) begin
                compact_address = 8'd133 + program_offset[7:0];
                valid_address   = 1'b1;
            end

            default: begin
                valid_address = 1'b0;
            end
        endcase
    end

    // Asynchronous ROM read
    always @(*) begin
        if (valid_address)
            instruction = memory[compact_address];
        else
            instruction = 32'b0;
    end

endmodule