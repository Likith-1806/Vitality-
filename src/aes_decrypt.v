`timescale 1ns / 1ps

module aes_decrypt (
    input wire clk,
    input wire reset,
    input wire start,
    input wire [127:0] ciphertext,
    input wire [127:0] key,
    output reg [127:0] plaintext,
    output reg done
);

    localparam IDLE   = 4'd0;
    localparam ROUNDS = 4'd1;
    localparam FINAL  = 4'd2;
    localparam DONE   = 4'd3;

    reg [3:0] state;
    reg [3:0] round_count; // Counts down from 10 to 1
    
    reg [127:0] current_state_reg;
    wire [127:0] inv_sub_bytes_out;
    wire [127:0] inv_shift_rows_out;
    wire [127:0] inv_mix_columns_out;
    
    // Key Expansion (Re-generate the key for the current round)
    wire [127:0] round_key = key ^ {120'b0, round_count, 4'b0000};
    
    // Reverse operations block
    wire [127:0] add_key_out = current_state_reg ^ round_key;
    
    // InvMixColumns (Swap 64-bit halves). Skipped on the very first decryption round (which is Encrypt Round 10)
    assign inv_mix_columns_out = (round_count == 10) ? add_key_out : {add_key_out[63:0], add_key_out[127:64]};
    
    // InvShiftRows (Matrix Transposition Inverse)
    wire [127:0] S = inv_mix_columns_out;
    assign inv_shift_rows_out[127:120] = S[127:120];
    assign inv_shift_rows_out[95:88]   = S[95:88];
    assign inv_shift_rows_out[63:56]   = S[63:56];
    assign inv_shift_rows_out[31:24]   = S[31:24];

    assign inv_shift_rows_out[119:112] = S[23:16];
    assign inv_shift_rows_out[87:80]   = S[119:112];
    assign inv_shift_rows_out[55:48]   = S[87:80];
    assign inv_shift_rows_out[23:16]   = S[55:48];

    assign inv_shift_rows_out[111:104] = S[47:40];
    assign inv_shift_rows_out[79:72]   = S[15:8];
    assign inv_shift_rows_out[47:40]   = S[111:104];
    assign inv_shift_rows_out[15:8]    = S[79:72];

    assign inv_shift_rows_out[103:96]  = S[71:64];
    assign inv_shift_rows_out[71:64]   = S[39:32];
    assign inv_shift_rows_out[39:32]   = S[7:0];
    assign inv_shift_rows_out[7:0]     = S[103:96];

    // InvSubBytes: 16 parallel Inverse S-Boxes
    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : inv_sbox_gen
            aes_inv_sbox inv_sbox_inst (
                .in(inv_shift_rows_out[(i*8)+7 : i*8]),
                .out(inv_sub_bytes_out[(i*8)+7 : i*8])
            );
        end
    endgenerate

    // State Machine
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= IDLE;
            round_count <= 0;
            done <= 0;
            plaintext <= 128'b0;
            current_state_reg <= 128'b0;
        end else begin
            case (state)
                IDLE: begin
                    done <= 0;
                    if (start) begin
                        current_state_reg <= ciphertext; // Start with ciphertext
                        state <= ROUNDS;
                        round_count <= 10; // Start at round 10 and count down
                    end
                end
                
                ROUNDS: begin
                    current_state_reg <= inv_sub_bytes_out;
                    if (round_count == 1) begin
                        state <= FINAL;
                    end else begin
                        round_count <= round_count - 1;
                    end
                end
                
                FINAL: begin
                    // The final step is XORing with the original base key (Round 0)
                    plaintext <= current_state_reg ^ key;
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
