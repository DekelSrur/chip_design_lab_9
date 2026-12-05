`timescale 1ns / 1ps

package c_fifo_pkg;
    import pkg_sys::*;
    import pkg_rgf::*;

    class tb_fifo_c;
        int          fifo_level;                // current number of words in the FIFO
        int          depth;                     // FIFO size
        logic        full;                      // public: sampled directly by the testbench
        int          almost_full_thr;           // almost_full is set when fifo_level >= this
        local logic  almost_full;
        local logic  overflow;

        function new(int depth           =      FIFO_DEPTH,
                     int almost_full_thr = int'(FIFO_AF_THR_RST));
            this.depth           = depth;
            this.almost_full_thr = almost_full_thr;
            fifo_level           = 0;
            overflow             = 1'b0;
            update_flags();
        endfunction

        local function void update_flags();
            full        = (fifo_level >= depth);
            almost_full = (fifo_level >= almost_full_thr);
        endfunction

        function logic get_almost_full();
            return almost_full;
        endfunction

        function logic get_overflow();
            return overflow;
        endfunction

        // back to the state after reset: empty FIFO, no overflow (depth and threshold are kept)
        function void reset();
            fifo_level = 0;
            overflow   = 1'b0;
            update_flags();
        endfunction

        // one write on the clk2 side: the level goes up by one, a write to a full FIFO is dropped
        function write();
            if (fifo_level >= depth) overflow = 1'b1;
            else begin
                fifo_level++;
                overflow = 1'b0;
            end
            update_flags();
        endfunction

        // one read on the clk1 side: the level goes down by one (it never goes below 0)
        function read();
            if (fifo_level > 0) fifo_level--;
            update_flags();
        endfunction
    endclass

endpackage
