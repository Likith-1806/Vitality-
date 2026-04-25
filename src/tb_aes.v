`timescale 1ns / 1ps

module tb_aes();

    reg clk;
    reg reset;
    reg enc_start;
    reg dec_start;
    reg [127:0] plaintext;
    reg [127:0] key;
    
    wire [127:0] ciphertext;
    wire [127:0] decrypted_text;
    wire enc_done;
    wire dec_done;

    // Instantiate the AES Encryptor
    aes_core encryptor (
        .clk(clk),
        .reset(reset),
        .start(enc_start),
        .plaintext(plaintext),
        .key(key),
        .ciphertext(ciphertext),
        .done(enc_done)
    );

    // Instantiate the AES Decryptor
    aes_decrypt decryptor (
        .clk(clk),
        .reset(reset),
        .start(dec_start),
        .ciphertext(ciphertext),
        .key(key),
        .plaintext(decrypted_text),
        .done(dec_done)
    );

    // Clock generation (100MHz)
    always #5 clk = ~clk;

    initial begin
        // Initialize Inputs
        clk = 0;
        reset = 1;
        enc_start = 0;
        dec_start = 0;
        
        // CHANGE YOUR TEXT HERE FOR THE SIMULATION
        // 128-bit text (16 characters)
        plaintext = 128'h00112233445566778899aabbccddeeff; 
        key       = 128'h000102030405060708090a0b0c0d0e0f;       
        
        // Reset the system
        #20;
        reset = 0;
        
        // --- 1. ENCRYPTION ---
        #10;
        enc_start = 1;
        
        // Wait one clock cycle, then lower start signal
        #10;
        enc_start = 0;
        
        // Wait for encryption to finish
        wait(enc_done);
        
        // --- 2. DECRYPTION ---
        #20;
        dec_start = 1;
        
        #10;
        dec_start = 0;
        
        // Wait for decryption to finish
        wait(dec_done);
        
        // --- 3. RESULTS ---
        $display("---------------------------------------------------------");
        $display("AES SIMULATION RESULTS");
        $display("Original Text  : %h", plaintext);
        $display("Key Used       : %h", key);
        $display("Ciphertext     : %h", ciphertext);
        $display("Decrypted Text : %h", decrypted_text);
        
        if (plaintext == decrypted_text) begin
            $display("\n>>> STATUS: MATCH! SUCCESS! <<<");
        end else begin
            $display("\n>>> STATUS: ERROR! MISMATCH! <<<");
        end
        $display("---------------------------------------------------------");
        
        #50;
        $finish;
    end

endmodule
