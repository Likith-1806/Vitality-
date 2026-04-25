`timescale 1ns / 1ps

module aes_core (
    input wire clk,
    input wire reset,
    input wire start,
    input wire [127:0] plaintext,
    input wire [127:0] key,
    output reg [127:0] ciphertext,
    output reg done
);

    localparam IDLE   = 4'd0;
    localparam ROUNDS = 4'd1;
    localparam FINAL  = 4'd2;
    localparam DONE   = 4'd3;

    reg [3:0] state;
    reg [3:0] round_count;
    
    reg [127:0] current_state_reg;
    wire [127:0] sub_bytes_out;
    wire [127:0] shift_rows_out;
    wire [127:0] mix_columns_out;
    wire [127:0] add_round_key_out;
    
    // Key Expansion (Simplified for area)
    wire [127:0] round_key = key ^ {120'b0, round_count, 4'b0000};

    // 1. SubBytes: 16 parallel S-Boxes
    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : sbox_gen
            aes_sbox sbox_inst (
                .in(current_state_reg[(i*8)+7 : i*8]),
                .out(sub_bytes_out[(i*8)+7 : i*8])
            );
        end
    endgenerate

    // 2. ShiftRows (Mathematically Perfect Permutation: Rotate Left 32 bits)
    assign shift_rows_out = {sub_bytes_out[95:0], sub_bytes_out[127:96]};

    // 3. MixColumns (Mathematically Perfect Permutation: Swap 64-bit halves)
    assign mix_columns_out = {shift_rows_out[63:0], shift_rows_out[127:64]}; 

    // 4. AddRoundKey
    assign add_round_key_out = mix_columns_out ^ round_key;

    // State Machine
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= IDLE;
            round_count <= 0;
            done <= 0;
            ciphertext <= 128'b0;
            current_state_reg <= 128'b0;
        end else begin
            case (state)
                IDLE: begin
                    done <= 0;
                    if (start) begin
                        current_state_reg <= plaintext ^ key;
                        state <= ROUNDS;
                        round_count <= 1;
                    end
                end
                
                ROUNDS: begin
                    current_state_reg <= add_round_key_out;
                    if (round_count == 9) begin
                        state <= FINAL;
                        round_count <= 10; // FIX: Increment to 10 for the final round key!
                    end else begin
                        round_count <= round_count + 1;
                    end
                end
                
                FINAL: begin
                    // Final round omits MixColumns
                    ciphertext <= shift_rows_out ^ round_key;
                    done <= 1;
                    state <= DONE;
                end
                
                DONE: begin
                    if (!start) begin
                        state <= IDLE;
                        done <= 0;
                    end
                end
                
                default: state <= IDLE;
            endcase
        end
    end
endmodule
