module data_memory (
    input wire clk,
    input wire reset,
    input wire enable,

    input wire MemRead,
    input wire MemWrite,

    input wire [31:0] Address,
    input wire [31:0] WriteData,

    output wire [31:0] ReadData
);

    // 2560 words x 32 bits -> Cyclone V M10K block RAM
    (* ramstyle = "M10K" *)
    reg [31:0] memory [0:2559];

    wire [11:0] word_address  = Address[13:2];
    wire        address_valid = (word_address < 12'd2560);
    wire        we            = !reset && enable && address_valid && MemWrite;

    reg [31:0] ram_q;
    reg        read_valid;

    // Pure synchronous single-port RAM template for M10K inference
    always @(posedge clk) begin
        if (we)
            memory[word_address] <= WriteData;
        ram_q <= memory[word_address];
    end

    // Track whether the read was valid on that clock edge
    always @(posedge clk) begin
        if (reset || !enable)
            read_valid <= 1'b0;
        else
            read_valid <= address_valid && MemRead;
    end

    assign ReadData = read_valid ? ram_q : 32'b0;

endmodule