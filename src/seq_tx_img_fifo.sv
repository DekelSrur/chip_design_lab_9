`timescale 1ns/1ps

module seq_tx_img_fifo 
    import pkg_sys::*; (

    input clk1, clk2,         // FIFO read to PC is on clk1, FIFO write from ROM is on clk2
    input rst_n,      
    fifo_if.fifo_read seq_bus,
    fifo_if.fifo_params params_bus
);

logic [0:PUSH_BYTES_NUM-2][FIFO_WIDTH-1:0] buffer_reg, buffer_reg_q;            // {R1,G1,B1},{R2,G2,B2},{R3,G3,B3}
logic [$clog2(PUSH_BYTES_NUM-1)-1:0] buffer_line;
logic inner_wr_en;
logic [FIFO_WIDTH-1:0] mem [0:FIFO_DEPTH-1];
logic [FIFO_ADDR:0] wr_pointer,        rd_pointer, rd_pointer_q; 
logic [FIFO_ADDR:0] wr_pointer_ff,     rd_pointer_ff; 
logic [FIFO_ADDR:0] wr_pointer_synced, rd_pointer_synced; 
logic [FIFO_ADDR:0] wr_ptr_b,          rd_ptr_b;
logic [FIFO_ADDR:0] wr_ptr_sync_b,     rd_ptr_sync_b;

function automatic logic [FIFO_ADDR:0] grey2binary(input logic [FIFO_ADDR:0] grey_in);
    logic [FIFO_ADDR:0] binary_out;
    binary_out [FIFO_ADDR-1] = grey_in [FIFO_ADDR-1];
    for (int i = FIFO_ADDR-2; i >= 0; i--) 
        binary_out [i] = binary_out [i+1] ^ grey_in [i];
endfunction

function automatic logic [FIFO_ADDR:0] binary2grey(input logic [FIFO_ADDR:0] binary_in);
    logic [FIFO_ADDR:0] grey_out;
    grey_out [FIFO_ADDR-1] = binary_in [FIFO_ADDR-1];
    for (int i = FIFO_ADDR-2; i >= 0; i--) 
        grey_out [i] = grey_out [i+1] ^ binary_in [i];
endfunction

always_comb begin : roatated_data_to_buffer // creating {R1,G1,B1},{R2,G2,B2},{R3,G3,B3} for the buffer

    for (int i = 1; i < PUSH_BYTES_NUM; i++)
    buffer_reg[i-1] = {seq_bus.red_push_px  [PUSH_WIDTH-1 - i*BYTE -: BYTE],
                       seq_bus.green_push_px[PUSH_WIDTH-1 - i*BYTE -: BYTE],
                       seq_bus.blue_push_px [PUSH_WIDTH-1 - i*BYTE -: BYTE]}; 
end

always_ff @(posedge clk1 or negedge rst_n) begin : buffer_write
    if (!rst_n) buffer_reg_q <= '0;
    else if (seq_bus.wr_en) buffer_reg_q <= buffer_reg;
end

always_ff @(posedge clk1 or negedge rst_n) begin : FIFO_write_from_buffer

    if (!rst_n) begin
        wr_pointer <= '0;
        buffer_line <= '0;
        inner_wr_en <= '0;
    end

    else if (!seq_bus.full) begin

        //writing R0,G0,B0 directrly to the FIFO
        if (seq_bus.wr_en) begin
            mem[wr_pointer[FIFO_ADDR-1:0]] <= {seq_bus.red_push_px  [PUSH_WIDTH-1 -: BYTE], 
                                seq_bus.green_push_px[PUSH_WIDTH-1 -: BYTE], 
                                seq_bus.blue_push_px [PUSH_WIDTH-1 -: BYTE]};
            wr_pointer <= binary2grey(grey2binary(wr_pointer) + 1);
            inner_wr_en <= '1;
        end

        // writing the next RGB from the buffer
        else if(inner_wr_en) begin
            mem[wr_pointer[FIFO_ADDR-1:0]] <= buffer_reg_q[buffer_line];
            wr_pointer <= binary2grey(grey2binary(wr_pointer) + 1);
            if (buffer_line == PUSH_BYTES_NUM - 2) begin
                buffer_line <= '0;
                inner_wr_en <= '0;
            end
            else buffer_line <= buffer_line + 1;
        end        
    end
end

always_ff @(posedge clk2 or negedge rst_n) begin : FIFO_read
    if (!rst_n) rd_pointer_q <= '0;
    else rd_pointer_q <= rd_pointer;        
end

always_ff @(posedge clk1 or negedge rst_n) begin : read_to_write_sync
    if (!rst_n) begin
        wr_pointer_ff <= '0;
        wr_pointer_synced <= '0;
    end
    else begin
        wr_pointer_ff <= wr_pointer;
        wr_pointer_synced <= wr_pointer_ff;
    end
end

always_ff @(posedge clk2 or negedge rst_n) begin : write_to_read_sync
    if (!rst_n) begin
        rd_pointer_ff <= '0;
        rd_pointer_synced <= '0;
    end
    else begin
        rd_pointer_ff <= rd_pointer_q;
        rd_pointer_synced <= rd_pointer_ff;
    end
end

always_comb begin : FIFO_read_comb
    // instant read from memory
    seq_bus.pop_px = mem[rd_pointer_q[FIFO_ADDR-1:0]];
    //allows reading only if not empty, otherwise points the same address                
    if (seq_bus.rd_en && !seq_bus.empty) rd_pointer = binary2grey(grey2binary(rd_pointer_q) + 1);
    else rd_pointer = rd_pointer_q;

end

assign rd_ptr_b = grey2binary(rd_pointer_q);
assign wr_ptr_b = grey2binary(wr_pointer);
assign rd_ptr_sync_b = grey2binary(rd_pointer_synced);
assign wr_ptr_sync_b = grey2binary(wr_pointer_synced);

always_comb begin : flow_ctrl
    
    // indicators generated instantly
    params_bus.level = wr_pointer - rd_pointer_q;
    
    // the next outputs sent both for seq_bus and params_bus 
    seq_bus.empty = (rd_ptr_b == wr_ptr_sync_b);        
    seq_bus.full = (rd_ptr_sync_b[FIFO_ADDR-1:0] == wr_ptr_b[FIFO_ADDR-1:0]) && (rd_ptr_sync_b[FIFO_ADDR] != wr_ptr_b[FIFO_ADDR]);
    seq_bus.almost_empty = (wr_ptr_sync_b - rd_ptr_b <= params_bus.almost_empty_threshold);
    seq_bus.almost_full = (wr_ptr_b - rd_ptr_sync_b >= params_bus.almost_full_threshold);
    seq_bus.overflow = seq_bus.wr_en && seq_bus.full;
    seq_bus.underflow = seq_bus.rd_en && seq_bus.empty;
end
endmodule
