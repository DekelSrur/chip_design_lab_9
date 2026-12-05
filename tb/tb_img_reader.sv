`timescale 1ns / 1ps

module tb_img_reader;
    import pkg_sys::*;
    import pkg_rgf::*;
    import c_fifo_pkg::*;

    logic                  clk1 = 0;        // the main system clock
    logic                  clk2 = 0;        // the clock the img_reader, ROM and FIFO wr_ptr are timed to
    logic                  rst_n;
    logic [ROM_ADDR_W-1:0] rom_addr;
    logic [PUSH_WIDTH-1:0] rom_red_data, rom_green_data, rom_blue_data; 
    logic                  start_img;
    logic                  enable = '1;
    fifo_if.fifo_write     fifo_bus;

    img_reader dut (
        .clk              (clk2),
        .start_img        (start_img),
        .enable           (enable),
        // FIFO
        .fifo_bus         (fifo_bus),
        // ROM
        .rom_red_data     (rom_red_data),
        .rom_green_data   (rom_green_data),
        .rom_blue_data    (rom_blue_data),
        .rom_addr         (rom_addr)

    );

// ----------------------------------- ROM -----------------------------------------------
// ---------------------------------------------------------------------------------------
    typedef struct packed {
    logic [PUSH_WIDTH-1:0] r, g, b;
    } rom_word_t;

    // the ROM generator encodes the RGB as the number of pixel that was picked
    function automatic rom_word_t gen_rom_word(logic [ROM_ADDR_W-1:0] rom_addr);
        rom_word_t word;
        logic [3*BYTE-1:0] pixel_num;
        for (int i = 0; i < PUSH_BYTES_NUM; i++) begin
            pixel_num = (3*BYTE)'(rom_addr) * PUSH_BYTES_NUM + (3*BYTE)'(i);      // pixel number = 4*addr + i
            word.r[PUSH_WIDTH-1 - i*BYTE -: BYTE] = pixel_num[3*BYTE-1 -: BYTE];  // pixel_num[23:16]
            word.g[PUSH_WIDTH-1 - i*BYTE -: BYTE] = pixel_num[2*BYTE-1 -: BYTE];  // pixel_num[15:8]
            word.b[PUSH_WIDTH-1 - i*BYTE -: BYTE] = pixel_num[BYTE-1   -: BYTE];  // pixel_num[7:0]
        end
        return word;
    endfunction

    always @(posedge clk2 or negedge rst_n) begin
        rom_red_data   <= gen_rom_word(rom_addr).r;
        rom_green_data <= gen_rom_word(rom_addr).g;
        rom_blue_data  <= gen_rom_word(rom_addr).b;
    end

// ------------------------------------- FIFO --------------------------------------------
// ---------------------------------------------------------------------------------------

    tb_fifo_c fifo_model = new();         // defaults: depth = FIFO_DEPTH, almost_full_thr = FIFO_AF_THR_RST

// ---------------------------------------------------------------------------------------

    task automatic reset ();
        rst_n = '0;
        repeat (2) @(posedge clk1); 
        rst_n = '1;
    endtask

    task automatic wait_for_wr_en(input int timeout_cycles = 5);
        int cycles = 0;
        while (!fifo_bus.wr_en && cycles < timeout_cycles) begin
            @(posedge clk2);
            cycles++;
        end
        if (!fifo_bus.wr_en)
            $error("[%0t] wr_en did not rise within %0d clk2 cycles", $time, timeout_cycles);
    endtask
    task automatic check_rotated_data(input logic [ROM_ADDR_W-1:0] rom_addr);
        rom_word_t exp_word = gen_rom_word(rom_addr);   // a function result can't be bit-selected, so keep it in a variable

        for (int i=0; i < PUSH_BYTES_NUM-1; i++) begin
            wait_for_wr_en();
            if (wr_data != {exp_word.r[PUSH_WIDTH-1 - (i+1)*BYTE -: BYTE],
                            exp_word.g[PUSH_WIDTH-1 - (i+1)*BYTE -: BYTE],
                            exp_word.b[PUSH_WIDTH-1 - (i+1)*BYTE -: BYTE]})
                $error("[%0t] ROM data not roatated correctly", $time);
        end
    endtask

    initial begin
        reset();
        @(posedge clk1)
        start_img = 1;
        @(posedge clk1)
    end

endmodule
