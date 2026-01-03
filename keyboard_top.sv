module keyboard_top (
    input  logic MAX10_CLK1_50,

    output logic [3:0] row_out,  // driven by FPGA → keypad rows
    input  logic [3:0] col_in,   // read by FPGA ← keypad columns

    output logic       key_validn,
    output logic [3:0] key_code,

    output logic [7:0] HEX0,
    output logic [7:0] HEX1,
    output logic [7:0] HEX2,
    output logic [7:0] HEX3,
    output logic [7:0] HEX4,
    output logic [7:0] HEX5,
    output logic [7:0] HEX6
);

    // ========================================
    // Map physical Arduino pins to signals
    // (Rows = outputs, Cols = inputs)
    // ========================================
    assign row_out[3] = ARDUINO_IO[7];
    assign row_out[2] = ARDUINO_IO[6];
    assign row_out[1] = ARDUINO_IO[5];
    assign row_out[0] = ARDUINO_IO[4];

    assign col_in[3] = ARDUINO_IO[3];
    assign col_in[2] = ARDUINO_IO[2];
    assign col_in[1] = ARDUINO_IO[1];
    assign col_in[0] = ARDUINO_IO[0];


    logic [23:0] currentNum;
    logic [3:0]  row_idx;
    logic [3:0]  col_idx;
    logic [4:0]  last_key;
    logic [1:0]  current_row;
    logic [7:0]  scan_counter;
    logic [3:0]  row_scan;
    logic [3:0]  row_stable, col_stable;
    logic        valid;

    // ========================================
    // Row scan generator
    // ========================================
    always_ff @(posedge MAX10_CLK1_50) begin
        scan_counter <= scan_counter + 1;
        if (scan_counter == 8'd255)
            current_row <= current_row + 1;
    end

    always_comb begin
        case (current_row)
            2'd0: row_scan = 4'b1110;
            2'd1: row_scan = 4'b1101;
            2'd2: row_scan = 4'b1011;
            2'd3: row_scan = 4'b0111;
            default: row_scan = 4'b1110;
        endcase
    end

    // ========================================
    // Debounce + metastability module
    // ========================================
    kb_db #(.DELAY(16)) debounce_inst (
        .clk(MAX10_CLK1_50),
        .rst(1'b0),
        .row_wires(row_out),
        .col_wires(col_in),
        .row_scan(row_scan),
        .row(row_stable),
        .col(col_stable),
        .valid(valid),
        .debounceOK()
    );

    // ========================================
    // Decode row/column into key index
    // ========================================
    always_comb begin
        row_idx = 4'd15;
        col_idx = 4'd15;

        casez (row_stable)
            4'b1110: row_idx = 0;
            4'b1101: row_idx = 1;
            4'b1011: row_idx = 2;
            4'b0111: row_idx = 3;
        endcase

        casez (col_stable)
            4'b1110: col_idx = 0;
            4'b1101: col_idx = 1;
            4'b1011: col_idx = 2;
            4'b0111: col_idx = 3;
        endcase
    end

    assign key_code  = (row_idx != 15 && col_idx != 15) ? (row_idx * 4 + col_idx) : 4'd15;
    assign key_validn = ~valid;

    // ========================================
    // Store keypress sequence
    // ========================================
    always_ff @(posedge MAX10_CLK1_50) begin
        if (!valid) begin
            last_key <= 5'b11111;
        end else if (valid && (key_code != last_key)) begin
            last_key <= key_code;
            if (key_code == 4'd12) begin // 'C' = clear
                currentNum <= 0;
            end else if (key_code != 4'd14) begin // ignore '#'
                currentNum <= {currentNum[19:0], key_code};
            end
        end
    end

    // ========================================
    // Hex display helper
    // ========================================
    function automatic logic [7:0] hex_to_seg(input logic [3:0] nibble);
        case (nibble)
            4'h0: hex_to_seg = 8'b11000000;
            4'h1: hex_to_seg = 8'b11111001;
            4'h2: hex_to_seg = 8'b10100100;
            4'h3: hex_to_seg = 8'b10110000;
            4'h4: hex_to_seg = 8'b10011001;
            4'h5: hex_to_seg = 8'b10010010;
            4'h6: hex_to_seg = 8'b10000010;
            4'h7: hex_to_seg = 8'b11111000;
            4'h8: hex_to_seg = 8'b10000000;
            4'h9: hex_to_seg = 8'b10010000;
            4'hA: hex_to_seg = 8'b10001000;
            4'hB: hex_to_seg = 8'b10000011;
            4'hC: hex_to_seg = 8'b11000110;
            4'hD: hex_to_seg = 8'b10100001;
            4'hE: hex_to_seg = 8'b10000110;
            4'hF: hex_to_seg = 8'b10001110;
            default: hex_to_seg = 8'b11111111;
        endcase
    endfunction

    always_comb begin
        HEX0 = 8'b11111111;
        HEX1 = hex_to_seg(currentNum[3:0]);
        HEX2 = hex_to_seg(currentNum[7:4]);
        HEX3 = hex_to_seg(currentNum[11:8]);
        HEX4 = hex_to_seg(currentNum[15:12]);
        HEX5 = hex_to_seg(currentNum[19:16]);
        HEX6 = hex_to_seg(currentNum[23:20]);
    end

endmodule
