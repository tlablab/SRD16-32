# t9_dual_display.s -- dual OLED panel isolation test
#
# The failure this is designed to catch is a WRITE ENABLE OR CLEAR LEAKING
# ACROSS PANELS, so the test is built around asymmetry:
#
#   HUD panel (TARGET=1)      drawn ONCE at startup, then NEVER touched again
#   Viewport  (TARGET=0)      cleared and redrawn EVERY frame
#
# If `clr` is not properly gated by target, the viewport's clear will wipe the
# HUD and the stripes vanish within one frame. If `we` is not gated, the
# viewport's moving box will start appearing on the HUD. Either failure is
# obvious at a glance -- no counting pixels.
#
# Surviving a few hundred viewport clears with the HUD intact is the pass
# condition.
#
# ---------------------------------------------------------------- CONTROLS
#   B[0]  redraw the HUD (proves the HUD path still works after the soak)
#   B[1]  freeze the viewport animation
#
# ------------------------------------------------------------------ PANELS
#   HUD      four horizontal stripes + a solid left bar. Static, unmistakable.
#   Viewport border + a box that slides left to right. Obviously animated.
#
# ---------------------------------------------------------------------- GPU
#   0x2140 CTRL   (W) bit0 run, bit1 clear -- both edge-triggered DOORBELLS
#   0x2144 STATUS (R) bit0 idle, bit1 clr_busy
#   0x2148 FRAMES (R) vsync counter
#   0x214C TARGET (R/W) 0 = viewport, 1 = HUD    <- the new register
#
# TARGET is a LEVEL, not a pulse: set it once and every subsequent clear and
# render goes to that panel until it is changed.
#
# ---------------------------------------------------------------- REGISTERS
#   r3  0x3000 command RAM     r8  0x2140 GPU base
#   r9  0x2000 port A          r10 0x2010 port B
#   r11 input byte             r12 command cursor
#   r4  box x position         r5  direction
#   r13, r14, r15 scratch

        li   r3,  0x3000
        li   r8,  0x2140
        li   r9,  0x2000
        li   r10, 0x2010

        li   r15, 0x3F
        sw   r15, 0(r9)          # DDRA: LEDs are outputs
        sw   r0,  0(r10)         # DDRB: all inputs

        li   r4, 4               # box x
        li   r5, 1               # direction

# ===========================================================================
# Draw the HUD ONCE. Nothing after this point ever targets panel 1 again
# unless B[0] is pressed.
# ===========================================================================
        # call draw_hud

# ===========================================================================
frame:
        li   r10, 0x2010
        lw   r11, 8(r10)
        andi r11, r11, 0xFF

        # ---- B[0]: redraw the HUD on demand ------------------------------
        andi r15, r11, 0x01
        beq  r15, r0, no_hud
        call draw_hud
no_hud:

        # ---- advance the box unless frozen -------------------------------
        andi r15, r11, 0x02
        bne  r15, r0, no_move
        beq  r5, r0, mv_left
        addi r4, r4, 2
        j    mv_clamp
mv_left:
        addi r4, r4, -2
mv_clamp:
        li   r13, 4
        slt  r14, r4, r13
        beq  r14, r0, mv_hi
        li   r4, 4
        li   r5, 1
mv_hi:
        li   r13, 100
        slt  r14, r13, r4
        beq  r14, r0, no_move
        li   r4, 100
        li   r5, 0
no_move:

        # ---- TARGET = 0, then clear and redraw the viewport --------------
        # This clear is the whole point of the test: it must NOT reach the
        # HUD's framebuffer.
        sw   r0, 12(r8)          # TARGET = 0
        li   r15, 2
        sw   r15, 0(r8)          # CTRL = clear
vp_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2         # clr_busy -- reports the SELECTED panel
        bne  r15, r0, vp_clr

        mv   r12, r3
        li   r13, 1              # CMD_LINE

        # border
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
        sw   r0,  0(r12)
        addi r12, r12, 4
        li   r14, 0x3F000
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r13, 0(r12)
        addi r12, r12, 4
        li   r14, 127
        sw   r14, 0(r12)
        addi r12, r12, 4
        li   r14, 0x3F07F
        sw   r14, 0(r12)
        addi r12, r12, 4

        # the moving box: four lines forming a 20x20 square at (r4, 20)
        call box_top
        call box_bot
        call box_lft
        call box_rgt

        sw   r0, 0(r12)          # CMD_NOP
        li   r15, 1
        sw   r15, 0(r8)          # CTRL = run

        # ---- LEDs: frame heartbeat ---------------------------------------
        li   r9, 0x2000

        # ---- sample FRAMES BEFORE ringing the doorbell ----
        lw   r14, 8(r8)          # NOTE: r14, not r15 -- r15 is used below
        li   r15, 1
        sw   r15, 0(r8)          # CTRL = run

        # ---- wait for the viewport render to COMPLETE ----
        # TARGET is a level. Changing it while the raster core is still
        # consuming commands sends the tail of this list to the other panel,
        # which is exactly the erratic dashes on the HUD.
vp_busy:
        lw   r15, 4(r8)
        andi r15, r15, 1
        bne  r15, r0, vp_busy    # wait for idle LOW  (render started)
vp_done:
        lw   r15, 4(r8)
        andi r15, r15, 1
        beq  r15, r0, vp_done    # wait for idle HIGH (render finished)

        # ---- LEDs, then vsync against the pre-sampled count ----
        li   r9, 0x2000
        sw   r14, 4(r9)
wait_vs:
        lw   r13, 8(r8)
        beq  r13, r14, wait_vs
        j    frame

# ===========================================================================
# draw_hud -- four stripes plus a solid left bar, on panel 1.
#
# Deliberately nothing like the viewport: horizontal lines where the viewport
# has a border and a box, so a leak in either direction is instantly visible.
# ===========================================================================
draw_hud:
        addi r2, r2, -8
        sw   r1, 0(r2)
        sw   r4, 4(r2)

        li   r15, 1
        sw   r15, 12(r8)         # TARGET = 1 (HUD)

        li   r15, 2
        sw   r15, 0(r8)          # clear the HUD
hud_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2
        bne  r15, r0, hud_clr

        mv   r12, r3
        li   r13, 1              # CMD_LINE

        # four full-width stripes at y = 8, 24, 40, 56
        li   r14, 8
        call hud_stripe
        li   r14, 24
        call hud_stripe
        li   r14, 40
        call hud_stripe
        li   r14, 56
        call hud_stripe

        # a solid left bar: eight vertical lines at x = 0..7
        li   r4, 0
hud_bar:
        li   r15, 8
        slt  r15, r4, r15
        beq  r15, r0, hud_end
        sw   r13, 0(r12)
        addi r12, r12, 4
        sw   r4,  0(r12)         # (x, 0)
        addi r12, r12, 4
        li   r15, 0x3F000
        add  r15, r15, r4        # (x, 63)
        sw   r15, 0(r12)
        addi r12, r12, 4
        addi r4, r4, 1
        j    hud_bar
hud_end:
        sw   r0, 0(r12)          # CMD_NOP
        li   r15, 1
        sw   r15, 0(r8)          # render the HUD

        # Wait for it to finish before returning. The viewport will change
        # TARGET immediately afterwards, and switching mid-render would send
        # the tail of this list to the wrong panel.
hud_busy:
        lw   r15, 4(r8)
        andi r15, r15, 1
        bne  r15, r0, hud_busy
hud_done:
        lw   r15, 4(r8)
        andi r15, r15, 1
        beq  r15, r0, hud_done

        lw   r4, 4(r2)
        lw   r1, 0(r2)
        addi r2, r2, 8
        ret

# emit one full-width horizontal line at y = r14
hud_stripe:
        slli r15, r14, 12
        sw   r13, 0(r12)
        addi r12, r12, 4
        sw   r15, 0(r12)         # (0, y)
        addi r12, r12, 4
        addi r15, r15, 127       # (127, y)
        sw   r15, 0(r12)
        addi r12, r12, 4
        ret

# ---- the moving box, 20x20 at (r4, 20) ------------------------------------
box_top:
        li   r13, 1
        sw   r13, 0(r12)
        addi r12, r12, 4
        li   r15, 20
        slli r15, r15, 12
        add  r15, r15, r4
        sw   r15, 0(r12)
        addi r12, r12, 4
        li   r15, 20
        slli r15, r15, 12
        addi r14, r4, 20
        add  r15, r15, r14
        sw   r15, 0(r12)
        addi r12, r12, 4
        ret
box_bot:
        li   r13, 1
        sw   r13, 0(r12)
        addi r12, r12, 4
        li   r15, 40
        slli r15, r15, 12
        add  r15, r15, r4
        sw   r15, 0(r12)
        addi r12, r12, 4
        li   r15, 40
        slli r15, r15, 12
        addi r14, r4, 20
        add  r15, r15, r14
        sw   r15, 0(r12)
        addi r12, r12, 4
        ret
box_lft:
        li   r13, 1
        sw   r13, 0(r12)
        addi r12, r12, 4
        li   r15, 20
        slli r15, r15, 12
        add  r15, r15, r4
        sw   r15, 0(r12)
        addi r12, r12, 4
        li   r15, 40
        slli r15, r15, 12
        add  r15, r15, r4
        sw   r15, 0(r12)
        addi r12, r12, 4
        ret
box_rgt:
        li   r13, 1
        sw   r13, 0(r12)
        addi r12, r12, 4
        li   r15, 20
        slli r15, r15, 12
        addi r14, r4, 20
        add  r15, r15, r14
        sw   r15, 0(r12)
        addi r12, r12, 4
        li   r15, 40
        slli r15, r15, 12
        addi r14, r4, 20
        add  r15, r15, r14
        sw   r15, 0(r12)
        addi r12, r12, 4
        ret