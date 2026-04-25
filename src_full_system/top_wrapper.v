`timescale 1ns / 1ps

module top_wrapper(
    input wire clk,
    input wire reset,
    input wire start,
    output wire uart_tx_out,
    output wire [3:0] led
);

    // Hardcoded test vectors for hardware verification
    wire [127:0] pt = 128'h0123456789abcdef0123456789abcdef;
    wire [127:0] key = 128'h00112233445566778899aabbccddeeff;
    
    wire [127:0] ct;
    wire enc_done;
    reg enc_start;
    
    wire [127:0] dec_pt;
    wire dec_done;
    reg dec_start;
    
    // Encryption Engine
    aes_core encrypt_engine (
        .clk(clk),
        .reset(reset),
        .start(enc_start),
        .plaintext(pt),
        .key(key),
        .ciphertext(ct),
        .done(enc_done)
    );
    
    // Decryption Engine
    aes_decrypt decrypt_engine (
        .clk(clk),
        .reset(reset),
        .start(dec_start),
        .ciphertext(ct),
        .key(key),
        .plaintext(dec_pt),
        .done(dec_done)
    );

    // UART Transmitter
    reg uart_start;
    reg [7:0] uart_data;
    wire uart_busy;
    
    uart_tx #(.CLKS_PER_BIT(868)) uart_inst (
        .clk(clk),
        .reset(reset),
        .tx_start(uart_start),
        .tx_data(uart_data),
        .tx(uart_tx_out),
        .tx_busy(uart_busy)
    );

    // System Controller State Machine
    localparam S_IDLE       = 4'd0;
    localparam S_ENCRYPT    = 4'd1;
    localparam S_WAIT_ENC   = 4'd2;
    localparam S_DECRYPT    = 4'd3;
    localparam S_WAIT_DEC   = 4'd4;
    localparam S_CHECK      = 4'd5;
    localparam S_UART_SEND  = 4'd6;
    localparam S_UART_WAIT  = 4'd7;
    localparam S_DONE       = 4'd8;

    reg [3:0] state;
    reg is_match;
    reg [3:0] char_idx;
    
    // Wire LEDs for visual indication on board
    assign led[0] = is_match;  // Green Light immediately if Match
    assign led[1] = (state >= S_CHECK) && !is_match; // Red Light immediately if Fail
    assign led[3:2] = 2'b00;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_IDLE;
            enc_start <= 0;
            dec_start <= 0;
            uart_start <= 0;
            is_match <= 0;
            char_idx <= 0;
            uart_data <= 0;
        end else begin
            case (state)
                S_IDLE: begin
                    if (start) begin
                        state <= S_ENCRYPT;
                    end
                end
                
                S_ENCRYPT: begin
                    enc_start <= 1;
                    state <= S_WAIT_ENC;
                end
                
                S_WAIT_ENC: begin
                    enc_start <= 0;
                    if (enc_done) begin
                        state <= S_DECRYPT;
                    end
                end
                
                S_DECRYPT: begin
                    dec_start <= 1;
                    state <= S_WAIT_DEC;
                end
                
                S_WAIT_DEC: begin
                    dec_start <= 0;
                    if (dec_done) begin
                        state <= S_CHECK;
                    end
                end
                
                S_CHECK: begin
                    if (dec_pt == pt) begin
                        is_match <= 1;
                    end else begin
                        is_match <= 0;
                    end
                    char_idx <= 0;
                    state <= S_UART_SEND;
                end
                
                S_UART_SEND: begin
                    if (!uart_busy && !uart_start) begin
                        if (char_idx < 7) begin
                            uart_start <= 1;
                            if (is_match) begin
                                case(char_idx)
                                    0: uart_data <= "M";
                                    1: uart_data <= "A";
                                    2: uart_data <= "T";
                                    3: uart_data <= "C";
                                    4: uart_data <= "H";
                                    5: uart_data <= "\r";
                                    6: uart_data <= "\n";
                                endcase
                            end else begin
                                case(char_idx)
                                    0: uart_data <= "F";
                                    1: uart_data <= "A";
                                    2: uart_data <= "I";
                                    3: uart_data <= "L";
                                    4: uart_data <= "!";
                                    5: uart_data <= "\r";
                                    6: uart_data <= "\n";
                                endcase
                            end
                            state <= S_UART_WAIT;
                        end else begin
                            state <= S_DONE;
                        end
                    end
                end
                
                S_UART_WAIT: begin
                    uart_start <= 0;
                    if (!uart_busy) begin
                        char_idx <= char_idx + 1;
                        state <= S_UART_SEND;
                    end
                end
                
                S_DONE: begin
                    if (!start) begin
                        state <= S_IDLE;
                    end
                end
                
                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
