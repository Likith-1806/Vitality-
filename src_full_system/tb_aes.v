`timescale 1ns / 1ps

module tb_aes;

    // Inputs
    reg clk;
    reg reset;
    reg start;

    // Outputs
    wire uart_tx_out;
    wire [3:0] led;

    // Instantiate the Unit Under Test (UUT)
    top_wrapper uut (
        .clk(clk), 
        .reset(reset), 
        .start(start), 
        .uart_tx_out(uart_tx_out),
        .led(led)
    );

    // 100 MHz Clock generation
    always #5 clk = ~clk;

    initial begin
        // Initialize Inputs
        clk = 0;
        reset = 1;
        start = 0;

        // Wait 100 ns for global reset to finish
        #100;
        reset = 0;
        
        // Wait another 50 ns and assert start
        #50;
        start = 1;
        
        // Hold start for one clock cycle
        #10;
        start = 0;

        // Wait for processing to complete.
        // Encryption takes 11 cycles = 110 ns.
        // Decryption takes 11 cycles = 110 ns.
        // UART transmission will take several milliseconds!
        // We will just wait long enough to see the UART start transmitting the first character
        // and the LED[0] (match LED) turn on.
        
        // Wait 300 ns to get past Encrypt and Decrypt
        #300;
        
        if (led[0] == 1) begin
            $display("SUCCESS: DECRYPTION MATCHED PLAINTEXT!");
        end else if (led[1] == 1) begin
            $display("FAIL: DECRYPTION DID NOT MATCH.");
            $display("Expected PT: %h", uut.pt);
            $display("Actual   PT: %h", uut.dec_pt);
            $display("Ciphertext : %h", uut.ct);
        end else begin
            $display("WAITING: Still processing...");
        end

        // Finish simulation (Don't wait for full UART, it takes too long in sim)
        $finish;
    end
      
endmodule
