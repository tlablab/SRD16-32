# hud.s -- status display on panel 1
#
# Text rendering lifted from d7_text.s, which was verified glyph-by-glyph
# against the 6x8 font. Same run-encoding: each glyph row is 5 bits, and
# consecutive set bits become ONE horizontal line rather than one command per
# pixel -- measured at 2.5x fewer primitives on real glyph data.
#
# ============================= LAYOUT =======================================
#
#   row 0   SPEED nnn          percentage of maximum
#   row 2   RANGE nnn          distance to the first active ship
#   row 4   SHIPS n            active object count
#   row 6   ==========         speed bar, one '=' per 10%
#
# 21 columns x 8 rows at 6x8 per cell.
#
# ========================= REFRESH RATE =====================================
#
# The HUD is redrawn every 8th frame, about 5 fps. Text does not need 43 fps,
# and on separate I2C buses the two panels transfer concurrently -- so the
# only cost of redrawing less often is that HUD renders stop competing with
# the viewport for GPU time. 200 ms of latency on a speed readout is
# imperceptible.
#
# ========================= THE TARGET RULE ==================================
#
# Every panel switch goes through set_target, which waits for the previous
# render to COMPLETE first. TARGET is a level: flipping it mid-render sends
# the tail of the current display list to the other panel. On hardware that
# showed as erratic dashes on the HUD and a juddering viewport.
#
# draw_hud switches to panel 1, draws, renders, waits, and switches BACK to
# panel 0 before returning -- so the caller never has to think about it.
#
# ------------------------------------------------------------------- MEMORY
#   0x0400  font, 95 glyphs, one row per byte (bit 4 = leftmost pixel)
#   0x0900  ORIENT / SPEED
#   0x0A00  object table
#   0x0E00  HUD label strings, built at startup
#   0x0F00  HUD scratch
#
# ---------------------------------------------------------------- REGISTERS
#   r3  HUD scratch base 0x0F00     r8  GPU base (reloaded after every call)
#   r12 command cursor              r13 primitives in the batch
#   r14 font base                   r4, r5, r6, r7, r9, r10, r11, r15 scratch

# ===========================================================================
# draw_hud -- render the whole status panel. Switches to panel 1 and back.
# ===========================================================================
draw_hud:
        addi r2, r2, -4
        sw   r1, 0(r2)

        li   r4, 1
        call set_target          # waits for the viewport render to finish
        li   r8, 0x2140

        li   r15, 2
        sw   r15, 0(r8)          # clear panel 1
hud_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2
        bne  r15, r0, hud_clr

        li   r3, 0x3000
        mv   r12, r3
        li   r13, 0
        li   r14, 0x0400         # font base

        # ---- SPEED as a percentage --------------------------------------
        li   r4, 0
        li   r5, 0
        li   r6, 0x0E00          # "SPEED"
        call draw_string
        li   r8, 0x2140
        li   r14, 0x0400

        li   r15, 0x0900
        lw   r7, 36(r15)         # SPEED, Q16.16, max 0x8000
        li   r15, 100
        mul  r7, r7, r15
        li   r15, 0x00008000
        div  r7, r7, r15         # -> 0..100
        li   r4, 6
        li   r5, 0
        call draw_number
        li   r8, 0x2140
        li   r14, 0x0400

        # ---- RANGE to the first active ship ------------------------------
        li   r4, 0
        li   r5, 2
        li   r6, 0x0E08          # "RANGE"
        call draw_string
        li   r8, 0x2140
        li   r14, 0x0400

        li   r15, 0x0A00
        lw   r7, 8(r15)          # object 0 z, Q16.16
        slt  r6, r7, r0          # absolute value
        beq  r6, r0, hud_rpos
        sub  r7, r0, r7
hud_rpos:
        srli r7, r7, 16          # -> whole world units
        li   r4, 6
        li   r5, 2
        call draw_number
        li   r8, 0x2140
        li   r14, 0x0400

        # ---- SHIPS: count active objects ---------------------------------
        li   r4, 0
        li   r5, 4
        li   r6, 0x0E10          # "SHIPS"
        call draw_string
        li   r8, 0x2140
        li   r14, 0x0400

        li   r9, 0               # index
        li   r10, 0              # count
hud_cnt:
        li   r15, 16
        slt  r15, r9, r15
        beq  r15, r0, hud_cnt_end
        slli r15, r9, 5
        li   r11, 0x0A00
        add  r15, r11, r15
        lw   r15, 16(r15)
        beq  r15, r0, hud_cnt_next
        addi r10, r10, 1
hud_cnt_next:
        addi r9, r9, 1
        j    hud_cnt
hud_cnt_end:
        mv   r7, r10
        li   r4, 6
        li   r5, 4
        call draw_number
        li   r8, 0x2140
        li   r14, 0x0400

        # ---- speed bar: one '=' per 10% ----------------------------------
        li   r15, 0x0900
        lw   r9, 36(r15)
        srli r9, r9, 12          # 0x8000 -> 8, near enough for a bar
        li   r10, 0              # column
hud_bar:
        slt  r15, r10, r9
        beq  r15, r0, hud_bar_end
        li   r7, 61              # '='
        mv   r4, r10
        li   r5, 6
        call draw_char
        li   r8, 0x2140
        li   r14, 0x0400
        addi r10, r10, 1
        j    hud_bar
hud_bar_end:

        call flush_batch
        li   r8, 0x2140

        # ---- back to the viewport ----------------------------------------
        li   r4, 0
        call set_target
        li   r8, 0x2140

        lw   r1, 0(r2)
        addi r2, r2, 4
        ret

# ===========================================================================
# flush_batch -- terminate the list, render, wait for completion, reset.
# ===========================================================================
flush_batch:
        beq  r13, r0, fb_ret
        sw   r0, 0(r12)          # CMD_NOP
        li   r15, 1
        sw   r15, 0(r8)          # CTRL = run
fb_busy:
        lw   r15, 4(r8)
        andi r15, r15, 1
        bne  r15, r0, fb_busy
fb_wait:
        lw   r15, 4(r8)
        andi r15, r15, 1
        beq  r15, r0, fb_wait
        li   r15, 0x3000
        mv   r12, r15
        li   r13, 0
fb_ret:
        ret

# ===========================================================================
# draw_run -- one horizontal line from (r4,r5) to (r6,r5).
# r6 == r4 draws a single pixel: a zero-length CMD_LINE emits exactly one
# fragment, because line_raster tests at_end AFTER emitting.
# Auto-flushes at 85 primitives, the command RAM's capacity.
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
        li   r8, 0x2140
dr_ok:
        lw   r4, 4(r2)
        lw   r5, 8(r2)
        lw   r6, 12(r2)
        li   r15, 1
        sw   r15, 0(r12)
        addi r12, r12, 4
        slli r15, r5, 12
        add  r15, r15, r4
        sw   r15, 0(r12)
        addi r12, r12, 4
        slli r15, r5, 12
        add  r15, r15, r6
        sw   r15, 0(r12)
        addi r12, r12, 4
        addi r13, r13, 1
        lw   r1, 0(r2)
        addi r2, r2, 16
        ret

# ===========================================================================
# draw_char -- glyph r7 at column r4, row r5.
#
# All loop state lives in the stack frame. BIT 4 IS THE LEFTMOST PIXEL
# (MSB-first in the low 5 bits) -- testing bit 0 first mirrors every
# asymmetric glyph, which is a subtle and very confusing failure.
#
# frame: 0 saved r1 | 4 glyph base | 8 px | 12 py | 16 row index | 20 saved r11
# ===========================================================================
draw_char:
        addi r2, r2, -24
        sw   r1,  0(r2)
        sw   r11, 20(r2)
        addi r7, r7, -32
        slli r7, r7, 3
        add  r7, r7, r14
        sw   r7, 4(r2)
        slli r15, r4, 2          # px = col*6 = col*4 + col*2
        slli r11, r4, 1
        add  r15, r15, r11
        sw   r15, 8(r2)
        slli r5, r5, 3           # py = row*8
        sw   r5, 12(r2)
        li   r15, 0
        sw   r15, 16(r2)
dc_row:
        lw   r15, 16(r2)
        li   r11, 8
        slt  r11, r15, r11
        beq  r11, r0, dc_done
        lw   r7, 4(r2)
        add  r7, r7, r15
        lbu  r7, 0(r7)           # this glyph row, one byte
        li   r6, -1              # run start, -1 = none open
        li   r11, 0
dc_bit:
        li   r4, 5
        slt  r4, r11, r4
        beq  r4, r0, dc_bit_end
        li   r4, 4               # test bit (4 - i): MSB first
        sub  r4, r4, r11
        srl  r4, r7, r4
        andi r4, r4, 1
        beq  r4, r0, dc_clear
        li   r4, -1
        bne  r6, r4, dc_next
        mv   r6, r11             # open a run here
        j    dc_next
dc_clear:
        li   r4, -1
        beq  r6, r4, dc_next
        call dc_emit
        li   r6, -1
dc_next:
        addi r11, r11, 1
        j    dc_bit
dc_bit_end:
        # close a run still open at the right edge -- missing this loses the
        # rightmost pixel of every glyph row ending in a set bit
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

# emit the run [r6 .. r11-1] on the current glyph row
dc_emit:
        addi r2, r2, -20
        sw   r1,  0(r2)
        sw   r6,  4(r2)
        sw   r7,  8(r2)
        sw   r11,12(r2)
        sw   r15,16(r2)
        lw   r4, 28(r2)          # px  (8 + 20)
        add  r4, r4, r6
        lw   r5, 32(r2)          # py  (12 + 20)
        add  r5, r5, r15
        lw   r6, 28(r2)
        addi r15, r11, -1
        add  r6, r6, r15
        call draw_run
        lw   r15,16(r2)
        lw   r11,12(r2)
        lw   r7,  8(r2)
        lw   r6,  4(r2)
        lw   r1,  0(r2)
        addi r2, r2, 20
        ret

# ===========================================================================
# draw_string -- NUL-terminated string at r6, from column r4, row r5.
# ===========================================================================
draw_string:
        addi r2, r2, -20
        sw   r1,  0(r2)
        sw   r4,  4(r2)
        sw   r5,  8(r2)
        sw   r6, 12(r2)
        sw   r11,16(r2)
ds_loop:
        lw   r6, 12(r2)
        lbu  r7, 0(r6)
        beq  r7, r0, ds_done
        lw   r4, 4(r2)
        li   r15, 21
        slt  r15, r4, r15
        beq  r15, r0, ds_done
        lw   r5, 8(r2)
        call draw_char
        lw   r4, 4(r2)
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
# draw_number -- unsigned decimal r7 at column r4, row r5.
#
# Digits are extracted into the frame FIRST and drawn afterwards. An earlier
# version in d3 kept the running value in a register across draw_char, which
# clobbers it -- that produced raw digit values instead of ASCII and rendered
# nothing. Anything live across a call belongs in memory.
#
# frame: 0 r1 | 4 col | 8 row | 12..24 up to four digits | 28 digit count
# ===========================================================================
draw_number:
        addi r2, r2, -32
        sw   r1, 0(r2)
        sw   r4, 4(r2)
        sw   r5, 8(r2)

        li   r9, 0               # digit count
        li   r10, 10
dn_split:
        rem  r11, r7, r10        # least significant digit first
        addi r11, r11, 48        # -> ASCII
        slli r15, r9, 2
        addi r15, r15, 12
        add  r15, r2, r15
        sw   r11, 0(r15)
        div  r7, r7, r10
        addi r9, r9, 1
        beq  r7, r0, dn_split_end
        li   r15, 4              # cap at four digits
        slt  r15, r9, r15
        bne  r15, r0, dn_split
dn_split_end:
        sw   r9, 28(r2)

        # emit most significant first
dn_emit:
        lw   r9, 28(r2)
        beq  r9, r0, dn_done
        addi r9, r9, -1
        sw   r9, 28(r2)
        slli r15, r9, 2
        addi r15, r15, 12
        add  r15, r2, r15
        lw   r7, 0(r15)
        lw   r4, 4(r2)
        lw   r5, 8(r2)
        call draw_char
        li   r8, 0x2140
        li   r14, 0x0400
        lw   r4, 4(r2)
        addi r4, r4, 1
        sw   r4, 4(r2)
        j    dn_emit
dn_done:
        lw   r5, 8(r2)
        lw   r4, 4(r2)
        lw   r1, 0(r2)
        addi r2, r2, 32
        ret

# ===========================================================================
# init_hud_strings -- the assembler has no .asciz, so build them with sb.
# 8 bytes apart at 0x0E00.
# ===========================================================================
init_hud_strings:
        li   r4, 0x0E00          # "SPEED"
        li   r5, 83
        sb   r5, 0(r4)
        li   r5, 80
        sb   r5, 1(r4)
        li   r5, 69
        sb   r5, 2(r4)
        li   r5, 69
        sb   r5, 3(r4)
        li   r5, 68
        sb   r5, 4(r4)
        sb   r0, 5(r4)

        addi r4, r4, 8           # "RANGE"
        li   r5, 82
        sb   r5, 0(r4)
        li   r5, 65
        sb   r5, 1(r4)
        li   r5, 78
        sb   r5, 2(r4)
        li   r5, 71
        sb   r5, 3(r4)
        li   r5, 69
        sb   r5, 4(r4)
        sb   r0, 5(r4)

        addi r4, r4, 8           # "SHIPS"
        li   r5, 83
        sb   r5, 0(r4)
        li   r5, 72
        sb   r5, 1(r4)
        li   r5, 73
        sb   r5, 2(r4)
        li   r5, 80
        sb   r5, 3(r4)
        li   r5, 83
        sb   r5, 4(r4)
        sb   r0, 5(r4)
        ret
