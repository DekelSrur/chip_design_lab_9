`timescale 1ns/1ps

interface fifo_if
    import pkg_sys::*;
();

logic [FIFO_WIDTH-1:0] wr_data, rd_data;
logic wr_en, rd_en;
logic [FIFO_ADDR:0] level;
logic almost_full, full, almost_empty, empty, overflow, underflow;
logic [FIFO_ADDR-1:0] almost_full_threshold, almost_empty_threshold;                                                                   // needs an update depending on the size of the rgf

modport fifo_read (
    input rd_en,
    output rd_data, almost_empty, empty, underflow
);

modport sequencer (
    output rd_en,
    input rd_data, almost_empty, empty, underflow
);

modport fifo_write(
    input wr_en, wr_data,
    output full, almost_full, overflow
);

modport img_reader(
    output wr_en, wr_data,
    input full, almost_full, overflow
);

modport fifo_params (
    input almost_full_threshold, almost_empty_threshold,
    output level, full, empty, almost_full, almost_empty, overflow, underflow
);

modport fifo_rgf (
    output almost_full_threshold, almost_empty_threshold,
    input level, full, empty, almost_full, almost_empty, overflow, underflow
);

endinterface