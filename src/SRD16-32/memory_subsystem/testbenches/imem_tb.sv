`timescale 1ns/1ps
 
module imem_tb;
 
    localparam int    ADDR_BITS = 13;
    localparam string HEX_FILE  = "prog.hex";
    localparam int    WORDS     = 1 << (ADDR_BITS - 2);
    localparam int    DUMP_N    = 32;

    logic        clk;
    logic [31:0] addr;
    logic [31:0] rdata;

    integer errors = 0, tests = 0;
    integer loaded = 0;

    imem #(.ADDR_BITS(ADDR_BITS), .INIT_FILE(HEX_FILE)) dut (
        .clk(clk), .addr(addr), .rdata(rdata)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    logic [31:0] shadow [0:WORDS-1];

    task automatic read_chk(input logic [31:0] a, input logic [31:0] exp,
                          input string tag);
    addr = a;
    @(negedge clk);
    tests++;
    if (rdata !== exp) begin
        errors++;
        $display("FAIL %-30s addr=%h  got %h  exp %h", tag, a, rdata, exp);
    end
    endtask

    integer i;
    logic [31:0] w0, w1;
 
    initial begin
        $readmemh(HEX_FILE, shadow);
     
        loaded = 0;
        for (i = 0; i < WORDS; i++) begin
            if (^shadow[i] === 1'bx) break;
            loaded++;
        end
     
        $display(" image file : %s", HEX_FILE);
        $display(" words read : %0d  (array holds %0d)", loaded, WORDS);
     
        if (loaded == 0) begin
            $display("");
            $display("  *** Unable to fead words. ***");
            $display("");
            errors++;
        end else begin
            $display("");
                for (i = 0; i < DUMP_N && i < loaded; i++)
                $display("  %8h  %8h", i * 4, shadow[i]);
            $display("");
        end
     
        addr = 32'h0;
        @(negedge clk);
     
        if (loaded > 0) begin
            $display("--- registered read timing ---");
            addr = 32'h0000_0000;
            @(negedge clk);
            w0 = rdata; 
            addr = 32'h0000_0004;
            #1;
            tests++;
            if (rdata !== w0) begin
                errors++;
                $display("FAIL: rdata changed without a clock edge");
            end
            @(negedge clk);
            w1 = rdata;
            tests++;
            if (w1 !== shadow[1]) begin
                errors++;
                $display("FAIL after clock: got %h exp %h", w1, shadow[1]);
            end

            $display("--- sequential fetch ---");
            for (i = 0; i < loaded && i < 64; i++)
            read_chk(i * 4, shadow[i], $sformatf("fetch word %0d", i));

            $display("--- low two address bits ignored ---");
            read_chk(32'h0000_0004, shadow[1], "addr 0x04");
            read_chk(32'h0000_0005, shadow[1], "addr 0x05 -> same word");
            read_chk(32'h0000_0006, shadow[1], "addr 0x06 -> same word");
            read_chk(32'h0000_0007, shadow[1], "addr 0x07 -> same word");
            read_chk(32'h0000_0008, shadow[2], "addr 0x08 -> next word");

            $display("--- address aliasing above the decoded range ---");
            read_chk(32'h0000_0000,               shadow[0], "addr 0");
            read_chk(32'h0000_0000 + (1<<ADDR_BITS), shadow[0], "addr + 2^K aliases to 0");
            read_chk(32'h0000_0004 + (1<<ADDR_BITS), shadow[1], "addr 4 + 2^K aliases to 1");
            read_chk(32'hFFFF_FFF0 & ~((1<<ADDR_BITS)-1), shadow[0], "top of memory aliases");

            $display("--- random access (2000 reads) ---");
            for (i = 0; i < 2000; i++) begin
                int unsigned idx;
                idx = $urandom_range(0, loaded - 1);
                read_chk(idx * 4, shadow[idx], "random");
            end
        end
     
        $display("\n==== imem_tb: %0d tests, %0d failures ====", tests, errors);
        if (errors == 0) $display("**** ALL PASSED ****");
        else             $display("**** %0d FAILURES ****", errors);
        $stop;
    end
 
endmodule