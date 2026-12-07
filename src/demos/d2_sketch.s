# d2_sketch.s -- demo 2: Etch-a-Sketch
#
# ---------------------------------------------------------------- CONTROLS
# Port B, read via PINB at 0x2018.
#
#   B[0]    pen: 0 = down (draws), 1 = up (moves without drawing)
#   B[1]    undo: drop the newest points while held
#   B[2]    speed: 0 = 1 px/frame, 1 = 3 px/frame
#   B[3]    clear the whole screen
#   B[4]    move left
#   B[5]    move right
#   B[6]    move up
#   B[7]    move down
#
# ---------------------------------------------------------------------- LEDs
# Port A: bit0 pen down, bit1 trail full, bit2 redrawing, bit5 heartbeat.
# ---------------------------------------------------------------- REGISTERS
# r1 is the link register and r2 the stack pointer per the ABI; this program
# uses no subroutines, so both are left alone.
#
#   r3  = 0x3000 command RAM base    r4  = cursor x      r5  = cursor y
#   r6  = prev x                     r7  = prev y
#   r8  = 0x2140 GPU CTRL base       r9  = 0x2000 port A base
#   r10 = 0x2010 port B base         r11 = input byte
#   r12 = command RAM write cursor (absolute address)
#   r13, r14, r15 = scratch
#
# ------------------------------------------------------------------- MEMORY
#   0x0000  trail_len     number of points stored
#   0x0004  (unused -- was redraw_frames before the always-replay rewrite)
#   0x0008  frame_parity  toggles each frame, drives the heartbeat LED
#   0x0100  trail_buf     up to 1024 points, packed {y[11:0], x[11:0]}
#                         4 KB, ending at 0x10FF. Sentinel 0xFFFFFFFF marks a
#                         pen-up break so replay does not connect across gaps.

        li   r3,  0x3000
        li   r8,  0x2140
        li   r9,  0x2000
        li   r10, 0x2010

        li   r13, 0x3F
        sw   r13, 0(r9)          # DDRA
        sw   r0,  0(r10)         # DDRB

        li   r4, 64              # cursor starts centre-ish
        li   r5, 32
        mv   r6, r4
        mv   r7, r5
        sw   r0, 0(r0)           # trail_len = 0
        sw   r0, 8(r0)           # frame_parity = 0

frame:
        lw   r11, 8(r10)         # PINB
        andi r11, r11, 0xFF

        andi r13, r11, 0x08
        beq  r13, r0, no_clear
        sw   r0, 0(r0)           # trail_len = 0 -- the frame's replay then
                                 # draws nothing, and the clear has already
                                 # wiped this bank
no_clear:

        andi r13, r11, 0x02
        beq  r13, r0, no_undo
        lw   r14, 0(r0)          # trail_len
        li   r13, 4
        slt  r15, r14, r13       # fewer than 4 left?
        beq  r15, r0, undo_ok
        mv   r14, r13            # clamp so length never goes negative
undo_ok:
        sub  r14, r14, r13
        sw   r14, 0(r0)
no_undo:

        mv   r6, r4              # remember where we were
        mv   r7, r5

        li   r14, 1              # step size
        andi r13, r11, 0x04      # B[2] fast
        beq  r13, r0, have_step
        li   r14, 3
have_step:

        andi r13, r11, 0x10      # left
        beq  r13, r0, no_left
        sub  r4, r4, r14
no_left:
        andi r13, r11, 0x20      # right
        beq  r13, r0, no_right
        add  r4, r4, r14
no_right:
        andi r13, r11, 0x40      # up
        beq  r13, r0, no_up
        sub  r5, r5, r14
no_up:
        andi r13, r11, 0x80      # down
        beq  r13, r0, no_down
        add  r5, r5, r14
no_down:

        slt  r13, r4, r0         # x < 0?
        beq  r13, r0, cx_hi
        li   r4, 0
cx_hi:
        li   r13, 127
        slt  r15, r13, r4        # x > 127?
        beq  r15, r0, cy_lo
        li   r4, 127
cy_lo:
        slt  r13, r5, r0
        beq  r13, r0, cy_hi
        li   r5, 0
cy_hi:
        li   r13, 63
        slt  r15, r13, r5
        beq  r15, r0, moved_chk
        li   r5, 63

moved_chk:
        bne  r4, r6, did_move
        bne  r5, r7, did_move
        j    check_rebuild       # stationary: nothing to record or draw
did_move:

        lw   r14, 0(r0)          # trail_len
        li   r13, 1024
        slt  r15, r14, r13       # room left?
        beq  r15, r0, trail_full

        andi r13, r11, 0x01
        beq  r13, r0, pen_is_down
        li   r13, -1             # 0xFFFFFFFF sentinel
        slli r15, r14, 2
        addi r15, r15, 0x100
        sw   r13, 0(r15)
        addi r14, r14, 1
        sw   r14, 0(r0)
        lw   r14, 0(r0)
pen_is_down:

        # store the point, packed {y,x}
        slli r13, r5, 12
        add  r13, r13, r4
        slli r15, r14, 2
        addi r15, r15, 0x100
        sw   r13, 0(r15)
        addi r14, r14, 1
        sw   r14, 0(r0)
trail_full:

check_rebuild:
        li   r13, 2
        sw   r13, 0(r8)          # CTRL = clear
wait_clr:
        lw   r13, 4(r8)
        andi r13, r13, 2         # clr_busy
        bne  r13, r0, wait_clr


        li   r14, 0
batch_loop:
        lw   r15, 0(r0)          # trail_len
        addi r13, r15, -1        # last valid segment start
        slt  r13, r14, r13
        beq  r13, r0, rebuild_done   # fewer than 2 points: nothing to draw

        mv   r12, r3             # command RAM cursor
        li   r13, 0              # segments emitted this batch

seg_loop:
        li   r15, 85
        slt  r15, r13, r15
        beq  r15, r0, batch_full

        lw   r15, 0(r0)
        addi r15, r15, -1
        slt  r15, r14, r15
        beq  r15, r0, batch_full

        slli r15, r14, 2
        addi r15, r15, 0x100
        lw   r9,  0(r15)         # p0
        lw   r10, 4(r15)         # p1

        li   r15, -1
        beq  r9,  r15, seg_skip
        beq  r10, r15, seg_skip

        li   r15, 1              # CMD_LINE
        sw   r15, 0(r12)
        addi r12, r12, 4
        sw   r9,  0(r12)
        addi r12, r12, 4
        sw   r10, 0(r12)
        addi r12, r12, 4
        addi r13, r13, 1         # one more segment in this batch
seg_skip:
        addi r14, r14, 1
        j    seg_loop

batch_full:
        sw   r0, 0(r12)          # CMD_NOP terminates the list

        li   r15, 1
        sw   r15, 0(r8)          # CTRL = run
wait_busy:
        lw   r15, 4(r8)
        andi r15, r15, 1         # idle
        bne  r15, r0, wait_busy  # spin until idle goes LOW
wait_done:
        lw   r15, 4(r8)
        andi r15, r15, 1
        beq  r15, r0, wait_done  # spin until idle goes HIGH again

        j    batch_loop

rebuild_done:
        li   r9,  0x2000
        li   r10, 0x2010

        mv   r6, r4
        mv   r7, r5

present:
        li   r13, 0
        andi r15, r11, 0x01
        bne  r15, r0, led_pen_up
        ori  r13, r13, 0x01
led_pen_up:
        lw   r15, 0(r0)
        li   r14, 1024
        slt  r14, r15, r14
        bne  r14, r0, led_not_full
        ori  r13, r13, 0x02
led_not_full:
        lw   r15, 0(r0)          # trail_len: bit2 lights when the trail
        beq  r15, r0, led_not_rebuild   # has any points in it
        ori  r13, r13, 0x04
led_not_rebuild:
        lw   r15, 8(r0)          # frame_parity
        beq  r15, r0, led_no_beat
        ori  r13, r13, 0x20
led_no_beat:
        sw   r13, 4(r9)          # PORTA

        # toggle the heartbeat
        lw   r15, 8(r0)
        xori r15, r15, 1
        sw   r15, 8(r0)

        lw   r15, 8(r8)          # FRAMES
wait_vs:
        lw   r13, 8(r8)
        beq  r13, r15, wait_vs

        j    frame