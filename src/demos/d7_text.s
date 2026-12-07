# d7_text.s -- demo 7: software text rendering
#
# Draws text from the 6x8 font using run-encoded horizontal lines. No sprite
# hardware -- each glyph row becomes one CMD_LINE per group of consecutive
# set bits.
#
# ---------------------------------------------------------------- CONTROLS
#   B[0]   show a live counter instead of the static banner
#   B[1]   freeze the counter
#
# ---------------------------------------------------------------------- FONT
# font6x8.hex loaded into dmem at byte address 0x0400.
# 95 glyphs, ASCII 0x20-0x7E, 8 rows each, ONE ROW PER BYTE.
# Glyphs are 5 px of ink in a 6 px cell.
#
#   addr = 0x0400 + (ch - 0x20)*8 + row
#
# BIT 4 IS THE LEFTMOST PIXEL (MSB-first in the low 5 bits). Testing bit 0
# first mirrors every asymmetric glyph -- 'B' renders as '.####' instead of
# '####.'. The bit walk tests bit (4 - i).
#
# ---------------------------------------------------------------- GEOMETRY
# 21 columns x 8 rows (126 of 128 px used).
#   x = col*6 = (col<<2) + (col<<1)
#   y = row*8 = row<<3
#
# ================== WHY RUNS, AND WHY REDRAW EVERYTHING ====================
#
# RUNS: a glyph row is 5 bits; consecutive set bits become ONE line rather
# than one command each. Measured 2.5x fewer commands on real glyph data
# (90 pixels -> 36 runs across '0','1','2',':'). The command RAM holds only
# 85 primitives, so this directly triples the text that fits per batch.
#
# FULL REDRAW EVERY FRAME: d2 established that incremental drawing is unsound
# here -- consecutive renders alternate framebuffer banks, so drawing only
# what changed leaves each bank with half the picture (it appeared there as a
# dashed line). A full screen of text is ~9% of a frame, so redrawing
# everything is affordable and removes a whole class of bug.
#
# NEVER EMIT AN EMPTY LIST: the buffer swap only happens after a render
# COMPLETES. An empty list means no doorbell, no swap, and the other bank
# keeps its stale image -- that is what made d2's clear look broken. This
# program always draws at least a corner pixel.
#
# ---------------------------------------------------------------- REGISTERS
# d7 needs real subroutines, so the convention matters more than in the flat
# demos. The d2 stray-segment bug was a routine clobbering a live register;
# here every routine keeps its loop state in a STACK FRAME rather than trying
# to hold it in registers across calls.
#
#   r1  link register            r2  stack pointer (grows down from 0x0FF0)
#
#   FIXED, never used as scratch:
#   r3  command RAM base 0x3000  r8  GPU CTRL 0x2140
#   r9  port A 0x2000            r10 port B 0x2010
#   r14 font base 0x0400
#
#   r12 command cursor (absolute)   r13 primitives in the current batch
#
#   r4-r7, r11, r15 argument/scratch
#
# ------------------------------------------------------------------- MEMORY
#   0x0000  counter
#   0x0400  font (760 bytes, from font6x8.hex)
#   0x0800  string literals (built at startup -- see init_strings)
#   0x0FF0  stack top

        li   r2,  0x0FF0
        li   r3,  0x3000
        li   r8,  0x2140
        li   r9,  0x2000
        li   r10, 0x2010
        li   r14, 0x0400

        li   r15, 0x3F
        sw   r15, 0(r9)          # DDRA: LEDs are outputs
        sw   r0,  0(r10)         # DDRB: all inputs
        sw   r0,  0(r0)          # counter = 0

        call init_strings

# ===========================================================================
frame:
        lw   r11, 8(r10)         # PINB
        andi r11, r11, 0xFF

        # ---- clear ------------------------------------------------------------
        li   r15, 2
        sw   r15, 0(r8)
wait_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2
        bne  r15, r0, wait_clr

        mv   r12, r3             # fresh batch
        li   r13, 0

        # ---- always emit at least one primitive (see header) ------------------
        li   r4, 127
        li   r5, 63
        mv   r6, r4
        call draw_run

        # ---- B[0] selects the screen ------------------------------------------
        andi r15, r11, 0x01
        bne  r15, r0, show_counter

        li   r4, 0
        li   r5, 0
        li   r6, 0x0800          # "SRD32IM"
        call draw_string

        li   r4, 0
        li   r5, 2
        li   r6, 0x0820          # "6x8 TEXT"
        call draw_string

        li   r4, 0
        li   r5, 4
        li   r6, 0x0840          # "0123456789"
        call draw_string

        li   r4, 0
        li   r5, 6
        li   r6, 0x0860          # "ABCXYZ abc"
        call draw_string
        j    finish_frame

show_counter:
        li   r4, 0
        li   r5, 2
        li   r6, 0x0880          # "COUNT"
        call draw_string

        lw   r7, 0(r0)
        li   r4, 0
        li   r5, 4
        call draw_number

        andi r15, r11, 0x02      # B[1] freezes
        bne  r15, r0, finish_frame
        lw   r15, 0(r0)
        addi r15, r15, 1
        sw   r15, 0(r0)

finish_frame:
        call flush_batch

        lw   r15, 0(r0)
        andi r15, r15, 0x3F
        sw   r15, 4(r9)          # counter on the LEDs

        lw   r15, 8(r8)          # vsync
wait_vs:
        lw   r7, 8(r8)
        beq  r7, r15, wait_vs
        j    frame

# ===========================================================================
# flush_batch -- terminate, render, wait, reset. Leaf; clobbers r15 only.
# ===========================================================================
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
# init_strings -- build the string literals in dmem.
#
# The assembler has no .asciz directive, so strings are written a byte at a
# time with sb. Verbose, but it exercises the byte-store path and needs no
# toolchain change.
# ===========================================================================
init_strings:
        addi r2, r2, -4
        sw   r1, 0(r2)

        # 0x0800: "SRD32IM"
        li   r4, 0x0800
        li   r5, 83
        sb   r5, 0(r4)           # S
        li   r5, 82
        sb   r5, 1(r4)           # R
        li   r5, 68
        sb   r5, 2(r4)           # D
        li   r5, 51
        sb   r5, 3(r4)           # 3
        li   r5, 50
        sb   r5, 4(r4)           # 2
        li   r5, 73
        sb   r5, 5(r4)           # I
        li   r5, 77
        sb   r5, 6(r4)           # M
        sb   r0, 7(r4)

        # 0x0820: "6x8 TEXT"
        li   r4, 0x0820
        li   r5, 54
        sb   r5, 0(r4)           # 6
        li   r5, 120
        sb   r5, 1(r4)           # x
        li   r5, 56
        sb   r5, 2(r4)           # 8
        li   r5, 32
        sb   r5, 3(r4)           # space
        li   r5, 84
        sb   r5, 4(r4)           # T
        li   r5, 69
        sb   r5, 5(r4)           # E
        li   r5, 88
        sb   r5, 6(r4)           # X
        li   r5, 84
        sb   r5, 7(r4)           # T
        sb   r0, 8(r4)

        # 0x0840: "0123456789"
        li   r4, 0x0840
        li   r5, 48
        li   r6, 0
ds_dig:
        li   r7, 10
        slt  r7, r6, r7
        beq  r7, r0, ds_dig_end
        add  r7, r4, r6
        add  r15, r5, r6
        sb   r15, 0(r7)
        addi r6, r6, 1
        j    ds_dig
ds_dig_end:
        add  r7, r4, r6
        sb   r0, 0(r7)

        # 0x0860: "ABCXYZ abc"
        li   r4, 0x0860
        li   r5, 65
        sb   r5, 0(r4)           # A
        li   r5, 66
        sb   r5, 1(r4)           # B
        li   r5, 67
        sb   r5, 2(r4)           # C
        li   r5, 88
        sb   r5, 3(r4)           # X
        li   r5, 89
        sb   r5, 4(r4)           # Y
        li   r5, 90
        sb   r5, 5(r4)           # Z
        li   r5, 32
        sb   r5, 6(r4)           # space
        li   r5, 97
        sb   r5, 7(r4)           # a
        li   r5, 98
        sb   r5, 8(r4)           # b
        li   r5, 99
        sb   r5, 9(r4)           # c
        sb   r0, 10(r4)

        # 0x0880: "COUNT"
        li   r4, 0x0880
        li   r5, 67
        sb   r5, 0(r4)           # C
        li   r5, 79
        sb   r5, 1(r4)           # O
        li   r5, 85
        sb   r5, 2(r4)           # U
        li   r5, 78
        sb   r5, 3(r4)           # N
        li   r5, 84
        sb   r5, 4(r4)           # T
        sb   r0, 5(r4)

        lw   r1, 0(r2)
        addi r2, r2, 4
        ret