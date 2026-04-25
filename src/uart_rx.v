`timescale 1ns / 1ps

// UART Receiver (115200 Baud at 100MHz clock)
module uart_rx #(parameter CLKS_PER_BIT = 868) (
    input wire clk,
    input wire reset,
    input wire rx,
    output reg rx_dv,
    output reg [7:0] rx_byte
);
    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;
    
    reg [1:0] state;
    reg [9:0] clk_count;
    reg [2:0] bit_index;
    
    // Double-register the RX input to prevent metastability
    reg rx_r1, rx_r2;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            rx_r1 <= 1'b1;
            rx_r2 <= 1'b1;
        end else begin
            rx_r1 <= rx;
            rx_r2 <= rx_r1;
        end
    end

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= IDLE;
            rx_dv <= 1'b0;
            rx_byte <= 8'h00;
            clk_count <= 0;
            bit_index <= 0;
        end else begin
            rx_dv <= 1'b0; // Default off
            
            case(state)
                IDLE: begin
                    clk_count <= 0;
                    bit_index <= 0;
                    if (rx_r2 == 1'b0) begin // Start bit detected
                        state <= START;
                    end
                end
                
                START: begin
                    if (clk_count == (CLKS_PER_BIT - 1) / 2) begin
                        if (rx_r2 == 1'b0) begin // Verify still low at middle of start bit
                            clk_count <= 0;
                            state <= DATA;
                        end else begin
                            state <= IDLE; // False alarm
                        end
                    end else begin
                        clk_count <= clk_count + 1;
                    end
                end
                
                DATA: begin
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1;
                    end else begin
                        clk_count <= 0;
                        rx_byte[bit_index] <= rx_r2; // Sample data bit
                        
                        if (bit_index < 7) begin
                            bit_index <= bit_index + 1;
                        end else begin
                            state <= STOP;
                        end
                    end
                end
                
                STOP: begin
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1;
                    end else begin
                        rx_dv <= 1'b1; // Pulse rx_dv for 1 clock cycle
                        clk_count <= 0;
                        state <= IDLE;
                    end
                end
                
                default: state <= IDLE;
            endcase
        end
    end
endmodule
