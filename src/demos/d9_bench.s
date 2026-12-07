# d9_bench.s -- self-timing SoC benchmark
#
# Runs six micro-benchmarks against a free-running hardware timer, computes
# MIPS for each, and displays the results as text. Everything is measured on
# the machine itself -- no host, no external instrumentation.
#
# ======================== HOW IT MEASURES =================================
#
# TIMER0 is configured as a free-running CYCLE COUNTER:
#   prescale 0  -> one tick per clock
#   no reload   -> just counts down from 0xFFFFFFFF
#   range       -> 159 seconds at 27 MHz, far more than needed
#
# The counter runs DOWN, so elapsed = t_start - t_end.
#
# Each benchmark is 1000 iterations of a 10-instruction body plus 2
# instructions of loop control = 12,000 instructions. The measurement itself
# (two MMIO loads and a subtract) costs about 2 cycles, which is 0.02% of a
# 12,000-cycle run -- below the noise, so it is not corrected for.
#
# ======================== THE ARITHMETIC ==================================
#
#   MIPS = instructions * clk_Hz / cycles
#
# Computed with one decimal place, as an integer:
#
#   MIPS_x10 = instr * CLK_MHZ * 10 / cycles
#            = 12000 * 27 * 10 / cycles
#            = 3,240,000 / cycles
#
# 3.24M fits comfortably in 32 bits (limit 2.15 billion), which is why the
# benchmark is sized at 12,000 instructions rather than a million -- at a
# million the numerator would overflow.
#
# `div` costs 36 cycles and blocks the pipeline, but it runs six times at the
# END, outside every timed region, so it does not affect any result.
#
# IF YOU CHANGE THE CLOCK (e.g. a 32 MHz PLL), edit CLK_NUM below.
#
# ========================== WHAT IT TESTS =================================
#
#   ALU     add/sub/and/or/xor/shift    -- 1 cycle each, the baseline
#   LOAD    lw from dmem                -- exposes load-use stalls
#   STORE   sw to dmem
#   BRANCH  taken branches              -- +2 cycles each, should be worst
#   MUL     multiply                    -- was 11 cycles, now ~4
#   DIV     divide                      -- 36 cycles, bit-serial
#
# Comparing ALU against BRANCH shows the pipeline flush penalty directly.
# Comparing MUL against ALU shows what the DSP multiplier bought.
#
# ---------------------------------------------------------------- REGISTERS
#   r1  link      r2  stack (0x0FF0)
#   r3  command RAM   r8  GPU CTRL   r9  port A   r14 font base
#   r12 cmd cursor    r13 batch count
#   r4-r7, r10, r11, r15  scratch
#
# ------------------------------------------------------------------- MEMORY
#   0x0020..0x0034  six cycle counts
#   0x0040..0x0054  six MIPS_x10 results
#   0x0400  font (from font6x8.hex)
#   0x0800  label strings
#   0x0FF0  stack top

        li   r2,  0x0FF0
        li   r9,  0x2000
        li   r14, 0x0400
        li   r15, 0x3F
        sw   r15, 0(r9)          # DDRA: LEDs

        call init_strings

        # ---- TIMER0 as a free-running cycle counter -------------------------
        li   r4, 0x2080
        li   r5, -1
        sw   r5, 0(r4)           # TCNT = 0xFFFFFFFF
        sw   r0, 4(r4)           # TRELD = 0 (unused, no auto-reload)
        li   r5, 1               # enable, prescale 0, NO auto-reload
        sw   r5, 8(r4)           # TCTRL

# ===========================================================================
# Benchmark 1: ALU -- 10 single-cycle ALU ops per iteration
# ===========================================================================
        li   r4, 0x2080
        lw   r10, 0(r4)          # t_start
        li   r5, 1000
b_alu:
        addi r6, r6, 1
        add  r6, r6, r7
        sub  r6, r6, r7
        and  r6, r6, r6
        or   r6, r6, r7
        xor  r6, r6, r7
        slli r6, r6, 1
        srli r6, r6, 1
        addi r7, r7, 1
        sub  r7, r7, r0
        addi r5, r5, -1
        bne  r5, r0, b_alu
        lw   r11, 0(r4)
        sub  r10, r10, r11       # counts DOWN, so start - end
        sw   r10, 32(r0)

# ===========================================================================
# Benchmark 2: LOAD -- 10 loads. Note the first use of each result is one
# instruction later, so this deliberately does NOT hit the load-use stall
# every time; it measures realistic load throughput.
# ===========================================================================
        li   r4, 0x2080
        lw   r10, 0(r4)
        li   r5, 1000
        li   r15, 0x0100
b_load:
        lw   r6,  0(r15)
        lw   r7,  4(r15)
        lw   r6,  8(r15)
        lw   r7, 12(r15)
        lw   r6, 16(r15)
        lw   r7, 20(r15)
        lw   r6, 24(r15)
        lw   r7, 28(r15)
        lw   r6, 32(r15)
        lw   r7, 36(r15)
        addi r5, r5, -1
        bne  r5, r0, b_load
        lw   r11, 0(r4)
        sub  r10, r10, r11
        sw   r10, 36(r0)

# ===========================================================================
# Benchmark 3: STORE
# ===========================================================================
        li   r4, 0x2080
        lw   r10, 0(r4)
        li   r5, 1000
        li   r15, 0x0100
b_store:
        sw   r6,  0(r15)
        sw   r6,  4(r15)
        sw   r6,  8(r15)
        sw   r6, 12(r15)
        sw   r6, 16(r15)
        sw   r6, 20(r15)
        sw   r6, 24(r15)
        sw   r6, 28(r15)
        sw   r6, 32(r15)
        sw   r6, 36(r15)
        addi r5, r5, -1
        bne  r5, r0, b_store
        lw   r11, 0(r4)
        sub  r10, r10, r11
        sw   r10, 40(r0)

# ===========================================================================
# Benchmark 4: BRANCH -- every branch is TAKEN, so each costs +2 cycles for
# the pipeline flush. This should be the worst result, and the gap against
# ALU is the flush penalty made visible.
# ===========================================================================
        li   r4, 0x2080
        lw   r10, 0(r4)
        li   r5, 1000
b_br:
        beq  r0, r0, bt1
bt1:    beq  r0, r0, bt2
bt2:    beq  r0, r0, bt3
bt3:    beq  r0, r0, bt4
bt4:    beq  r0, r0, bt5
bt5:    beq  r0, r0, bt6
bt6:    beq  r0, r0, bt7
bt7:    beq  r0, r0, bt8
bt8:    beq  r0, r0, bt9
bt9:    beq  r0, r0, bt10
bt10:
        addi r5, r5, -1
        bne  r5, r0, b_br
        lw   r11, 0(r4)
        sub  r10, r10, r11
        sw   r10, 44(r0)

# ===========================================================================
# Benchmark 5: MUL
# ===========================================================================
        li   r4, 0x2080
        lw   r10, 0(r4)
        li   r5, 1000
        li   r6, 12345
        li   r7, 6789
b_mul:
        mul  r15, r6, r7
        mul  r15, r6, r7
        mul  r15, r6, r7
        mul  r15, r6, r7
        mul  r15, r6, r7
        mul  r15, r6, r7
        mul  r15, r6, r7
        mul  r15, r6, r7
        mul  r15, r6, r7
        mul  r15, r6, r7
        addi r5, r5, -1
        bne  r5, r0, b_mul
        lw   r11, 0(r4)
        sub  r10, r10, r11
        sw   r10, 48(r0)

# ===========================================================================
# Benchmark 6: DIV -- bit-serial, 36 cycles, so expect roughly a tenth of
# the ALU figure.
# ===========================================================================
        li   r4, 0x2080
        lw   r10, 0(r4)
        li   r5, 1000
        li   r6, 123456
        li   r7, 789
b_div:
        div  r15, r6, r7
        div  r15, r6, r7
        div  r15, r6, r7
        div  r15, r6, r7
        div  r15, r6, r7
        div  r15, r6, r7
        div  r15, r6, r7
        div  r15, r6, r7
        div  r15, r6, r7
        div  r15, r6, r7
        addi r5, r5, -1
        bne  r5, r0, b_div
        lw   r11, 0(r4)
        sub  r10, r10, r11
        sw   r10, 52(r0)

# ===========================================================================
# Convert each cycle count to MIPS x10.
#
#   MIPS_x10 = instr * CLK_MHZ * 10 / cycles = 12000 * 270 / cycles
#            = 3,240,000 / cycles
#
# CHANGE THIS CONSTANT IF THE CLOCK CHANGES: at 32 MHz it becomes 3,840,000.
# ===========================================================================
        li   r5, 0               # index 0..5
conv_loop:
        li   r15, 6
        slt  r15, r5, r15
        beq  r15, r0, conv_done
        slli r15, r5, 2
        addi r15, r15, 32
        lw   r6, 0(r15)          # cycles
        li   r7, 3240000         # 12000 instr x 27 MHz x 10
        div  r7, r7, r6
        slli r15, r5, 2
        addi r15, r15, 64
        sw   r7, 0(r15)          # MIPS x10
        addi r5, r5, 1
        j    conv_loop
conv_done:

# ===========================================================================
# Display the results. Static -- the numbers do not change, so this just
# redraws the same screen every frame.
# ===========================================================================
        li   r3, 0x3000
        li   r8, 0x2140
disp:
        li   r15, 2
        sw   r15, 0(r8)          # clear
dw_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2
        bne  r15, r0, dw_clr

        mv   r12, r3
        li   r13, 0

        li   r4, 0
        li   r5, 0
        li   r6, 0x0800          # "SRD16 MIPS"
        call draw_string

        li   r11, 0              # row index 0..5
row_loop:
        li   r15, 6
        slt  r15, r11, r15
        beq  r15, r0, rows_done

        # label at column 0
        slli r15, r11, 3
        li   r4, 0x0810
        add  r6, r4, r15         # each label is 8 bytes apart
        li   r4, 0
        addi r5, r11, 2          # rows 2..7
        call draw_string

        # value at column 8, as xx.x
        slli r15, r11, 2
        addi r15, r15, 64
        lw   r7, 0(r15)          # MIPS x10
        li   r4, 8
        addi r5, r11, 2
        call draw_fixed1

        addi r11, r11, 1
        j    row_loop
rows_done:
        call flush_batch

        lw   r15, 8(r8)          # vsync
dw_vs:
        lw   r7, 8(r8)
        beq  r7, r15, dw_vs
        j    disp

# ===========================================================================
# draw_fixed1 -- print r7 (a value x10) as "N.N" at column r4, row r5.
# ===========================================================================
draw_fixed1:
        # Fixed-width "NN.N" -- four columns, always. An earlier version
        # relied on draw_number leaving the next free column in r4, but it
        # does not return that, so the decimal point landed unpredictably.
        # Fixed positions are simpler and the values are all under 100.
        addi r2, r2, -24
        sw   r1,  0(r2)
        sw   r4,  4(r2)
        sw   r5,  8(r2)

        li   r6, 10
        rem  r15, r7, r6         # fractional digit
        sw   r15, 12(r2)
        div  r7, r7, r6          # whole part
        sw   r7, 16(r2)

        # tens digit (blank if zero)
        li   r6, 10
        div  r15, r7, r6
        sw   r15, 20(r2)
        beq  r15, r0, df_units
        addi r7, r15, 48
        lw   r4, 4(r2)
        lw   r5, 8(r2)
        call draw_char
df_units:
        lw   r7, 16(r2)
        li   r6, 10
        rem  r7, r7, r6
        addi r7, r7, 48
        lw   r4, 4(r2)
        addi r4, r4, 1
        lw   r5, 8(r2)
        call draw_char

        li   r7, 46              # '.'
        lw   r4, 4(r2)
        addi r4, r4, 2
        lw   r5, 8(r2)
        call draw_char

        lw   r7, 12(r2)
        addi r7, r7, 48
        lw   r4, 4(r2)
        addi r4, r4, 3
        lw   r5, 8(r2)
        call draw_char

        lw   r5,  8(r2)
        lw   r4,  4(r2)
        lw   r1,  0(r2)
        addi r2, r2, 24
        ret
flush_batch:
        beq  r13, r0, fb_ret
        sw   r0, 0(r12)          # CMD_NOP

        li   r15, 1
        sw   r15, 0(r8)          # run

        # Both polls are required: the first confirms the render started (idle
        # drops 1 cycle after the doorbell), the second that it finished, so
        # the next batch cannot overwrite the command RAM mid-render. No vsync
        # wait -- that would cap output at one batch per frame.
fb_busy:
        lw   r15, 4(r8)
        andi r15, r15, 1
        bne  r15, r0, fb_busy
fb_wait:
        lw   r15, 4(r8)
        andi r15, r15, 1
        beq  r15, r0, fb_wait

        mv   r12, r3
        li   r13, 0
fb_ret:
        ret

# ===========================================================================
# draw_run -- one horizontal line from (r4,r5) to (r6,r5).
# r6 == r4 gives a single pixel: a zero-length CMD_LINE emits exactly one
# fragment, because line_raster tests at_end AFTER emitting.
# Auto-flushes at 85 primitives. Saves r1 (calls flush_batch). Clobbers r15.
# ===========================================================================
draw_run:
        addi r2, r2, -16
        sw   r1, 0(r2)
        sw   r4, 4(r2)
        sw   r5, 8(r2)
        sw   r6, 12(r2)

        li   r15, 85
        slt  r15, r13, r15
        bne  r15, r0, dr_ok
        call flush_batch
dr_ok:
        lw   r4, 4(r2)
        lw   r5, 8(r2)
        lw   r6, 12(r2)

        li   r15, 1              # CMD_LINE
        sw   r15, 0(r12)
        addi r12, r12, 4
        slli r15, r5, 12
        add  r15, r15, r4
        sw   r15, 0(r12)         # (x0,y)
        addi r12, r12, 4
        slli r15, r5, 12
        add  r15, r15, r6
        sw   r15, 0(r12)         # (x1,y)
        addi r12, r12, 4
        addi r13, r13, 1

        lw   r1, 0(r2)
        addi r2, r2, 16
        ret

# ===========================================================================
# draw_char -- draw one glyph.  r4 = column, r5 = row, r7 = character.
#
# All loop state lives in the stack frame, not registers. An earlier attempt
# kept it in registers and spilled around each draw_run call; the save/restore
# became tangled and produced a bug. Memory is slower but the whole screen is
# only ~9% of a frame, so correctness wins easily.
#
# frame layout (offsets from r2):
#   0  saved r1     4  glyph base addr   8  px (col*6)
#  12  row index   16  run start (-1 = none)   20  saved r11
# ===========================================================================
draw_char:
        addi r2, r2, -24
        sw   r1,  0(r2)
        sw   r11, 20(r2)

        addi r7, r7, -32         # glyph base = font + (ch-0x20)*8
        slli r7, r7, 3
        add  r7, r7, r14
        sw   r7, 4(r2)

        slli r15, r4, 2          # px = col*6
        slli r11, r4, 1
        add  r15, r15, r11
        sw   r15, 8(r2)

        slli r5, r5, 3           # py base = row*8
        sw   r5, 12(r2)          # reuse slot 12 for py base first

        li   r15, 0
        sw   r15, 16(r2)         # will hold the row index

dc_row:
        lw   r15, 16(r2)         # row index
        li   r11, 8
        slt  r11, r15, r11
        beq  r11, r0, dc_done

        lw   r7, 4(r2)           # glyph base
        add  r7, r7, r15
        lbu  r7, 0(r7)           # the row byte

        # r7 = row bits, r15 = row index
        # walk bits 4..0, tracking an open run in r6 (-1 = none)
        li   r6, -1
        li   r11, 0              # bit index 0..4

dc_bit:
        li   r4, 5
        slt  r4, r11, r4
        beq  r4, r0, dc_bit_end

        li   r4, 4               # test bit (4 - i)
        sub  r4, r4, r11
        srl  r4, r7, r4
        andi r4, r4, 1

        beq  r4, r0, dc_clear

        # bit SET: open a run if none is open
        li   r4, -1
        bne  r6, r4, dc_next     # already open
        mv   r6, r11             # open at this bit index
        j    dc_next

dc_clear:
        # bit CLEAR: close an open run, if any
        li   r4, -1
        beq  r6, r4, dc_next
        call dc_emit             # emits [r6 .. r11-1]
        li   r6, -1

dc_next:
        addi r11, r11, 1
        j    dc_bit

dc_bit_end:
        # close a run still open at the right edge. Missing this loses the
        # rightmost pixel of every glyph row ending in a set bit -- a subtle
        # and very common bug.
        li   r4, -1
        beq  r6, r4, dc_row_next
        call dc_emit

dc_row_next:
        lw   r15, 16(r2)
        addi r15, r15, 1
        sw   r15, 16(r2)
        j    dc_row

dc_done:
        lw   r11, 20(r2)
        lw   r1,  0(r2)
        addi r2, r2, 24
        ret

# ---- dc_emit: emit the run [r6 .. r11-1] on the current glyph row ----------
# Uses the caller's frame via r2 offsets (24 bytes further down after its own
# push). Saves everything draw_run would disturb.
dc_emit:
        addi r2, r2, -20
        sw   r1,  0(r2)
        sw   r6,  4(r2)
        sw   r7,  8(r2)
        sw   r11,12(r2)
        sw   r15,16(r2)

        lw   r4, 28(r2)          # px      (8 + 20)
        add  r4, r4, r6          # x0 = px + run_start

        lw   r5, 32(r2)          # py base (12 + 20)
        add  r5, r5, r15         # y = py + row index

        lw   r6, 28(r2)          # px again
        addi r15, r11, -1        # last set bit index
        add  r6, r6, r15         # x1 = px + (i-1)

        call draw_run

        lw   r15,16(r2)
        lw   r11,12(r2)
        lw   r7,  8(r2)
        lw   r6,  4(r2)
        lw   r1,  0(r2)
        addi r2, r2, 20
        ret

# ===========================================================================
# draw_string -- r4 = column, r5 = row, r6 = pointer to a NUL-terminated string
# Stops at column 21.
# ===========================================================================
draw_string:
        addi r2, r2, -20
        sw   r1,  0(r2)
        sw   r4,  4(r2)          # current column
        sw   r5,  8(r2)          # row
        sw   r6, 12(r2)          # pointer
        sw   r11,16(r2)

ds_loop:
        lw   r6, 12(r2)
        lbu  r7, 0(r6)           # next character
        beq  r7, r0, ds_done

        lw   r4, 4(r2)
        li   r15, 21
        slt  r15, r4, r15
        beq  r15, r0, ds_done    # off the right edge

        lw   r5, 8(r2)
        call draw_char

        lw   r4, 4(r2)           # advance
        addi r4, r4, 1
        sw   r4, 4(r2)
        lw   r6, 12(r2)
        addi r6, r6, 1
        sw   r6, 12(r2)
        j    ds_loop

ds_done:
        lw   r11,16(r2)
        lw   r6, 12(r2)
        lw   r5,  8(r2)
        lw   r4,  4(r2)
        lw   r1,  0(r2)
        addi r2, r2, 20
        ret

# ===========================================================================
# draw_number -- r7 = value, r4 = column, r5 = row. Unsigned decimal.
#
# Deliberately avoids div: it costs ~32 cycles and blocks the pipeline.
# Repeated subtraction against descending powers of ten is faster here and
# needs no table lookup beyond the constants themselves.
#
# Leading zeros are suppressed, except that zero itself prints "0".
# ===========================================================================
draw_number:
        addi r2, r2, -24
        sw   r1,  0(r2)
        sw   r4,  4(r2)          # column
        sw   r5,  8(r2)          # row
        sw   r7, 12(r2)          # value
        sw   r11,16(r2)
        sw   r6, 20(r2)

        li   r11, 10000          # current divisor
        li   r6, 0               # have we printed a digit yet?

dn_loop:
        beq  r11, r0, dn_done

        li   r7, 0               # digit
        lw   r15,12(r2)          # value
dn_sub:
        slt  r4, r15, r11        # value < divisor?
        bne  r4, r0, dn_digit
        sub  r15, r15, r11
        addi r7, r7, 1
        j    dn_sub

dn_digit:
        sw   r15,12(r2)          # remaining value

        # suppress leading zeros, but always print the final digit
        bne  r7, r0, dn_print
        bne  r6, r0, dn_print
        li   r4, 1
        beq  r11, r4, dn_print   # divisor == 1: this is the last digit
        j    dn_advance

dn_print:
        li   r6, 1
        addi r7, r7, 48          # '0'
        lw   r4, 4(r2)
        lw   r5, 8(r2)
        call draw_char
        lw   r4, 4(r2)
        addi r4, r4, 1
        sw   r4, 4(r2)

dn_advance:
        # divisor /= 10, by repeated subtraction of divisor/10... simpler:
        # walk a fixed sequence 10000, 1000, 100, 10, 1, 0
        li   r4, 10000
        beq  r11, r4, dn_d1000
        li   r4, 1000
        beq  r11, r4, dn_d100
        li   r4, 100
        beq  r11, r4, dn_d10
        li   r4, 10
        beq  r11, r4, dn_d1
        li   r11, 0
        j    dn_loop
dn_d1000:
        li   r11, 1000
        j    dn_loop
dn_d100:
        li   r11, 100
        j    dn_loop
dn_d10:
        li   r11, 10
        j    dn_loop
dn_d1:
        li   r11, 1
        j    dn_loop

dn_done:
        lw   r6, 20(r2)
        lw   r11,16(r2)
        lw   r7, 12(r2)
        lw   r5,  8(r2)
        lw   r4,  4(r2)
        lw   r1,  0(r2)
        addi r2, r2, 24
        ret


# ===========================================================================
# init_strings -- the assembler has no .asciz, so strings are built with sb.
# Labels sit 8 bytes apart from 0x0810 so the display loop can index them
# with a simple shift.
# ===========================================================================
init_strings:
        addi r2, r2, -4
        sw   r1, 0(r2)

        # 0x0800 "SRD16 MIPS"
        li   r4, 0x0800
        li   r5, 83
        sb   r5, 0(r4)          # 'S'
        li   r5, 82
        sb   r5, 1(r4)          # 'R'
        li   r5, 68
        sb   r5, 2(r4)          # 'D'
        li   r5, 49
        sb   r5, 3(r4)          # '1'
        li   r5, 54
        sb   r5, 4(r4)          # '6'
        li   r5, 32
        sb   r5, 5(r4)          # ' '
        li   r5, 77
        sb   r5, 6(r4)          # 'M'
        li   r5, 73
        sb   r5, 7(r4)          # 'I'
        li   r5, 80
        sb   r5, 8(r4)          # 'P'
        li   r5, 83
        sb   r5, 9(r4)          # 'S'
        sb   r0, 10(r4)

        # 0x0810 "ALU"
        li   r4, 0x0810
        li   r5, 65
        sb   r5, 0(r4)          # 'A'
        li   r5, 76
        sb   r5, 1(r4)          # 'L'
        li   r5, 85
        sb   r5, 2(r4)          # 'U'
        sb   r0, 3(r4)

        # 0x0818 "LOAD"
        li   r4, 0x0818
        li   r5, 76
        sb   r5, 0(r4)          # 'L'
        li   r5, 79
        sb   r5, 1(r4)          # 'O'
        li   r5, 65
        sb   r5, 2(r4)          # 'A'
        li   r5, 68
        sb   r5, 3(r4)          # 'D'
        sb   r0, 4(r4)

        # 0x0820 "STORE"
        li   r4, 0x0820
        li   r5, 83
        sb   r5, 0(r4)          # 'S'
        li   r5, 84
        sb   r5, 1(r4)          # 'T'
        li   r5, 79
        sb   r5, 2(r4)          # 'O'
        li   r5, 82
        sb   r5, 3(r4)          # 'R'
        li   r5, 69
        sb   r5, 4(r4)          # 'E'
        sb   r0, 5(r4)

        # 0x0828 "BRANCH"
        li   r4, 0x0828
        li   r5, 66
        sb   r5, 0(r4)          # 'B'
        li   r5, 82
        sb   r5, 1(r4)          # 'R'
        li   r5, 65
        sb   r5, 2(r4)          # 'A'
        li   r5, 78
        sb   r5, 3(r4)          # 'N'
        li   r5, 67
        sb   r5, 4(r4)          # 'C'
        li   r5, 72
        sb   r5, 5(r4)          # 'H'
        sb   r0, 6(r4)

        # 0x0830 "MUL"
        li   r4, 0x0830
        li   r5, 77
        sb   r5, 0(r4)          # 'M'
        li   r5, 85
        sb   r5, 1(r4)          # 'U'
        li   r5, 76
        sb   r5, 2(r4)          # 'L'
        sb   r0, 3(r4)

        # 0x0838 "DIV"
        li   r4, 0x0838
        li   r5, 68
        sb   r5, 0(r4)          # 'D'
        li   r5, 73
        sb   r5, 1(r4)          # 'I'
        li   r5, 86
        sb   r5, 2(r4)          # 'V'
        sb   r0, 3(r4)

        lw   r1, 0(r2)
        addi r2, r2, 4
        ret
