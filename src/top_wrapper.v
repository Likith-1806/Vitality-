`timescale 1ns / 1ps

module top_wrapper(
    input wire clk,
    input wire reset,
    input wire start,         // Optional local switch if needed, but not strictly required
    input wire uart_rx_in,    // UART receive pin
    output wire uart_tx_out,  // UART transmit pin
    output wire [3:0] led     // Debugging LEDs
);

    // Hardcoded key for this demonstration
    wire [127:0] key = 128'h00112233445566778899aabbccddeeff;
    
    // Internal registers and wires for AES pipeline
    reg [127:0] pt;          // Plaintext buffer from UART
    wire [127:0] ct;         // Ciphertext from encryptor
    wire enc_done;
    reg enc_start;
    
    wire [127:0] dec_pt;     // Decrypted plaintext from decryptor
    wire dec_done;
    reg dec_start;
    
    // UART signals
    wire rx_dv;
    wire [7:0] rx_byte;
    
    reg uart_tx_start;
    reg [7:0] uart_tx_data;
    wire uart_tx_busy;

    // --- Instantiate UART Receiver ---
    uart_rx #(.CLKS_PER_BIT(868)) rx_inst (
        .clk(clk),
        .reset(reset),
        .rx(uart_rx_in),
        .rx_dv(rx_dv),
        .rx_byte(rx_byte)
    );
    
    // --- Instantiate UART Transmitter ---
    uart_tx #(.CLKS_PER_BIT(868)) tx_inst (
        .clk(clk),
        .reset(reset),
        .tx_start(uart_tx_start),
        .tx_data(uart_tx_data),
        .tx(uart_tx_out),
        .tx_busy(uart_tx_busy)
    );

    // --- Instantiate Encryption Engine ---
    aes_core encrypt_engine (
        .clk(clk),
        .reset(reset),
        .start(enc_start),
        .plaintext(pt),
        .key(key),
        .ciphertext(ct),
        .done(enc_done)
    );
    
    // --- Instantiate Decryption Engine ---
    aes_decrypt decrypt_engine (
        .clk(clk),
        .reset(reset),
        .start(dec_start),
        .ciphertext(ct),
        .key(key),
        .plaintext(dec_pt),
        .done(dec_done)
    );

    // System Controller State Machine
    localparam S_RECEIVE    = 4'd0;
    localparam S_ENCRYPT    = 4'd1;
    localparam S_WAIT_ENC   = 4'd2;
    localparam S_DECRYPT    = 4'd3;
    localparam S_WAIT_DEC   = 4'd4;
    localparam S_TRANSMIT   = 4'd5;
    localparam S_TX_WAIT    = 4'd6;

    reg [3:0] state;
    reg [4:0] byte_count; // Counts up to 16 bytes
    
    // Wire LEDs for visual indication on board
    assign led[0] = (state == S_RECEIVE); // Waiting for input
    assign led[1] = (state == S_ENCRYPT) || (state == S_WAIT_ENC);
    assign led[2] = (state == S_DECRYPT) || (state == S_WAIT_DEC);
    assign led[3] = (state == S_TRANSMIT) || (state == S_TX_WAIT);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_RECEIVE;
            enc_start <= 0;
            dec_start <= 0;
            uart_tx_start <= 0;
            byte_count <= 0;
            pt <= 128'b0;
            uart_tx_data <= 8'b0;
        end else begin
            case (state)
                S_RECEIVE: begin
                    if (rx_dv) begin
                        // Shift in the new byte into plaintext buffer (Big Endian logic for string characters)
                        // MSB is received first. Ex: pt[127:120] -> byte 0, pt[119:112] -> byte 1, etc.
                        pt <= {pt[119:0], rx_byte};
                        
                        if (byte_count == 15) begin
                            byte_count <= 0;
                            state <= S_ENCRYPT;
                        end else begin
                            byte_count <= byte_count + 1;
                        end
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
                        byte_count <= 0;
                        state <= S_TRANSMIT;
                    end
                end
                
                S_TRANSMIT: begin
                    if (!uart_tx_busy && !uart_tx_start) begin
                        if (byte_count < 16) begin
                            uart_tx_start <= 1;
                            // Extract byte to transmit. Since we shifted left on receive, 
                            // the first received byte is now at the top of dec_pt[127:120].
                            case (byte_count)
                                0:  uart_tx_data <= dec_pt[127:120];
                                1:  uart_tx_data <= dec_pt[119:112];
                                2:  uart_tx_data <= dec_pt[111:104];
                                3:  uart_tx_data <= dec_pt[103:96];
                                4:  uart_tx_data <= dec_pt[95:88];
                                5:  uart_tx_data <= dec_pt[87:80];
                                6:  uart_tx_data <= dec_pt[79:72];
                                7:  uart_tx_data <= dec_pt[71:64];
                                8:  uart_tx_data <= dec_pt[63:56];
                                9:  uart_tx_data <= dec_pt[55:48];
                                10: uart_tx_data <= dec_pt[47:40];
                                11: uart_tx_data <= dec_pt[39:32];
                                12: uart_tx_data <= dec_pt[31:24];
                                13: uart_tx_data <= dec_pt[23:16];
                                14: uart_tx_data <= dec_pt[15:8];
                                15: uart_tx_data <= dec_pt[7:0];
                            endcase
                            state <= S_TX_WAIT;
                        end else begin
                            // Done sending 16 bytes
                            byte_count <= 0;
                            state <= S_RECEIVE;
                        end
                    end
                end
                
                S_TX_WAIT: begin
                    uart_tx_start <= 0;
                    if (!uart_tx_busy) begin
                        byte_count <= byte_count + 1;
                        state <= S_TRANSMIT;
                    end
                end
                
                default: state <= S_RECEIVE;
            endcase
        end
    end

endmodule
