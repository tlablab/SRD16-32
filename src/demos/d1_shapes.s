# d1_shapes.s -- demo 1: switch-controlled shape viewer
#
# Reads port B every frame and rebuilds the display list from it. Proves the
# whole input path on real hardware: pin -> synchroniser -> MMIO -> CPU ->
# display list -> GPU -> OLED.
#
# ---------------------------------------------------------------- CONTROLS
# Port B, read via PINB at 0x2018.
#
#   B[1:0]  shape:  00 triangle   01 rectangle   10 starburst   11 all three
#   B[2]    freeze the automatic drift when HIGH
#   B[3]    invert: draw ONLY the border, no shape
#   B[4]    button: move left
#   B[5]    button: move right
#   B[6]    button: move up
#   B[7]    button: move down
#
# Buttons are read ACTIVE HIGH. If yours are active low (a switch to ground
# with PULL_MODE=UP, the usual arrangement), uncomment the `xori` marked
# ACTIVE-LOW below.
#
# ---------------------------------------------------------------------- LEDs
# Port A's low six bits. Active low in hardware but inverted at the top level,
# so writing 1 lights an LED. Shows the shape select, so you can tell the
# program is alive even if the panel stays dark.
#
# ------------------------------------------------------------------- TIMING
# One redraw per OLED frame (~43 fps), so input is sampled every ~23 ms. That
# doubles as a crude debounce, but a very fast tap can be missed -- a known
# limitation of polling in the frame loop.
#
# ---------------------------------------------------------------- REGISTERS
# NOTE r1 is the LINK register (call writes it, ret reads it) and r2 is the
# stack pointer per the ABI. Neither is used as a base pointer here, and this
# program uses NO subroutines at all -- the display list is built by
# straight-line code -- so r1/r2 are left entirely alone.
#
#   r3  = 0x3000 command RAM base      r4  = px          r5  = py
#   r6  = dir_x                        r7  = dir_y
#   r8  = 0x2140 GPU CTRL base         r9  = 0x2000 port A base
#   r10 = 0x2010 port B base           r11 = input byte
#   r12 = command RAM write cursor (an ABSOLUTE address, not an offset)
#   r13, r14, r15 = scratch

        li   r3,  0x3000
        li   r8,  0x2140
        li   r9,  0x2000
        li   r10, 0x2010

        # ---- port A: low 6 bits are outputs (the LEDs) -------------------
        li   r13, 0x3F
        sw   r13, 0(r9)          # DDRA = 0x3F

        # ---- port B: all inputs (the reset default, set explicitly) ------
        sw   r0, 0(r10)          # DDRB = 0x00

        # ---- animation state ---------------------------------------------
        li   r4, 2               # px
        li   r5, 2               # py
        li   r6, 1               # dir_x: 1 = right
        li   r7, 1               # dir_y: 1 = down

frame:
        # ---- read the switches/buttons -----------------------------------
        lw   r11, 8(r10)         # PINB
        andi r11, r11, 0xFF
        # ACTIVE-LOW: uncomment if your buttons pull to ground
        # xori r11, r11, 0xFF

        # ---- LEDs show the shape select ----------------------------------
        andi r13, r11, 0x03
        sw   r13, 4(r9)          # PORTA

        # ---- buttons nudge the position ----------------------------------
        andi r13, r11, 0x10      # B[4] left
        beq  r13, r0, no_left
        addi r4, r4, -2
no_left:
        andi r13, r11, 0x20      # B[5] right
        beq  r13, r0, no_right
        addi r4, r4, 2
no_right:
        andi r13, r11, 0x40      # B[6] up
        beq  r13, r0, no_up
        addi r5, r5, -2
no_up:
        andi r13, r11, 0x80      # B[7] down
        beq  r13, r0, no_down
        addi r5, r5, 2
no_down:

        # ---- automatic drift, unless frozen by B[2] ----------------------
        andi r13, r11, 0x04
        bne  r13, r0, no_drift

        beq  r6, r0, drift_xl
        addi r4, r4, 1
        j    drift_y
drift_xl:
        addi r4, r4, -1
drift_y:
        beq  r7, r0, drift_yu
        addi r5, r5, 1
        j    no_drift
drift_yu:
        addi r5, r5, -1
no_drift:

        # ---- clamp and bounce: x in 2..95, y in 2..37 --------------------
        li   r13, 2
        slt  r14, r4, r13
        beq  r14, r0, x_hi
        li   r4, 2
        li   r6, 1
x_hi:
        li   r13, 95
        slt  r14, r13, r4
        beq  r14, r0, y_lo
        li   r4, 95
        li   r6, 0
y_lo:
        li   r13, 2
        slt  r14, r5, r13
        beq  r14, r0, y_hi
        li   r5, 2
        li   r7, 1
y_hi:
        li   r13, 37
        slt  r14, r13, r5
        beq  r14, r0, build
        li   r5, 37
        li   r7, 0

# ---------------------------------------------------------------------------
# Build the display list.
#
# r12 holds the ABSOLUTE address of the next word, so every emit is
# `sw <val>, 0(r12)` then `addi r12, r12, 4`. An absolute cursor avoids
# per-store address arithmetic, which matters because the store offset must be
# a fixed immediate.
#
# Vertex packing throughout: (y << 12) | x.
# ---------------------------------------------------------------------------
build:
        mv   r12, r3             # cursor = command RAM base

        # ---- border: 4 lines, always drawn -------------------------------
        li   r13, 1              # CMD_LINE
        sw   r13, 0(r12)
        addi r12, r12, 4
        sw   r0,  0(r12)         # (0,0)
        addi r12, r12, 4
        li   r14, 127            # (127,0)
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r13, 0(r12)
        addi r12, r12, 4
        li   r14, 0x3F000        # (0,63)
        sw   r14, 0(r12)
        addi r12, r12, 4
        li   r14, 0x3F07F        # (127,63)
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r13, 0(r12)
        addi r12, r12, 4
        sw   r0,  0(r12)         # (0,0)
        addi r12, r12, 4
        li   r14, 0x3F000        # (0,63)
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r13, 0(r12)
        addi r12, r12, 4
        li   r14, 127            # (127,0)
        sw   r14, 0(r12)
        addi r12, r12, 4
        li   r14, 0x3F07F        # (127,63)
        sw   r14, 0(r12)
        addi r12, r12, 4

        # ---- B[3] set: border only ---------------------------------------
        andi r13, r11, 0x08
        bne  r13, r0, emit_end

        # ---- dispatch on the shape select --------------------------------
        andi r13, r11, 0x03
        beq  r13, r0, do_tri
        li   r14, 1
        beq  r13, r14, do_rect
        li   r14, 2
        beq  r13, r14, do_star
        j    do_all

# ---- triangle: (px,py) (px+30,py+8) (px+12,py+24) ------------------------
do_tri:
        li   r13, 2              # CMD_TRI
        sw   r13, 0(r12)
        addi r12, r12, 4
        slli r14, r5, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 8
        slli r14, r13, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        addi r13, r4, 12
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        j    emit_end

# ---- rectangle: a 30x24 box from four lines ------------------------------
do_rect:
        li   r15, 1              # CMD_LINE, held for the block

        sw   r15, 0(r12)         # top
        addi r12, r12, 4
        slli r14, r5, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4
        slli r14, r5, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r15, 0(r12)         # bottom
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r15, 0(r12)         # left
        addi r12, r12, 4
        slli r14, r5, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r15, 0(r12)         # right
        addi r12, r12, 4
        slli r14, r5, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        j    emit_end

# ---- starburst: centre (px+15,py+12) to each corner ----------------------
do_star:
        li   r15, 1              # CMD_LINE

        sw   r15, 0(r12)         # to top-left
        addi r12, r12, 4
        addi r13, r5, 12
        slli r14, r13, 12
        addi r13, r4, 15
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        slli r14, r5, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r15, 0(r12)         # to top-right
        addi r12, r12, 4
        addi r13, r5, 12
        slli r14, r13, 12
        addi r13, r4, 15
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        slli r14, r5, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r15, 0(r12)         # to bottom-left
        addi r12, r12, 4
        addi r13, r5, 12
        slli r14, r13, 12
        addi r13, r4, 15
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r15, 0(r12)         # to bottom-right
        addi r12, r12, 4
        addi r13, r5, 12
        slli r14, r13, 12
        addi r13, r4, 15
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        j    emit_end

# ---- all three ------------------------------------------------------------
# Straight-line duplication rather than calls, keeping r1/r2 untouched. Worst
# case is ~30 words against a 256-word command RAM, so there is no pressure.
do_all:
        li   r13, 2              # CMD_TRI
        sw   r13, 0(r12)
        addi r12, r12, 4
        slli r14, r5, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 8
        slli r14, r13, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        addi r13, r4, 12
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4

        li   r15, 1              # the box
        sw   r15, 0(r12)
        addi r12, r12, 4
        slli r14, r5, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4
        slli r14, r5, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r15, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4
        addi r13, r5, 24
        slli r14, r13, 12
        addi r13, r4, 30
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r15, 0(r12)         # one diagonal, so "all" looks distinct
        addi r12, r12, 4
        addi r13, r5, 12
        slli r14, r13, 12
        addi r13, r4, 15
        add  r14, r14, r13
        sw   r14, 0(r12)
        addi r12, r12, 4
        slli r14, r5, 12
        add  r14, r14, r4
        sw   r14, 0(r12)
        addi r12, r12, 4

emit_end:
        sw   r0, 0(r12)          # CMD_NOP terminates the list

        # ---- clear, then render ------------------------------------------
        li   r13, 2
        sw   r13, 0(r8)          # CTRL = clear
wait_clr:
        lw   r13, 4(r8)          # STATUS
        andi r13, r13, 2         # clr_busy
        bne  r13, r0, wait_clr

        li   r13, 1
        sw   r13, 0(r8)          # CTRL = run

        # ---- wait for the frame boundary (vsync) -------------------------
        # This is the ONLY wait needed, and it deliberately does NOT poll for
        # the render to finish first.
        #
        # An earlier version tried to observe idle going low ("wait until
        # busy, then until idle again"). That does not work: gpu_run is a
        # ONE-CYCLE pulse, and an MMIO read takes several cycles to come back
        # through the pipeline, so the whole render can complete before the
        # first STATUS read lands -- idle is never seen low and the loop spins
        # forever.
        #
        # It is also unnecessary. Drawing costs ~4,700 cycles (four border
        # lines plus a shape) against 627,907 cycles per OLED frame, so the
        # render is finished long before vsync arrives. And the hardware swap
        # FSM only presents a buffer once a render has actually completed, so
        # a torn frame is impossible even if that margin ever shrank.
        lw   r15, 8(r8)          # FRAMES
wait_vs:
        lw   r13, 8(r8)
        beq  r13, r15, wait_vs

        j    frame