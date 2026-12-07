# d5_cube.s -- demo 5: wireframe spinning cube
#
# Real 3D: eight vertices rotated about two axes with a fixed-point sine
# table, projected orthographically, drawn as twelve lines.
#
# ---------------------------------------------------------------- CONTROLS
#   B[1:0]  speed: 00 paused  01 slow  10 normal  11 fast
#   B[2]    rotate about Y only (otherwise Y and X together)
#   B[4]    single-step one frame while held (use with speed = 00)
#   B[5]    reverse direction
#
# LEDs: low 6 bits of the Y angle, so rotation is visible with the panel off.
#
# ===================== WHY THIS IS AFFORDABLE ==============================
#
# The 32-cycle blocking multiplier sounds like it should dominate a 3D demo.
# It does not, because eight vertices is not many:
#
#   rotation, 8 vertices x 8 muls x 32 cyc = 2,048 cycles   0.33% of a frame
#   drawing 12 edges                       = 1,476 cycles   0.24%
#   full clear                             = 8,192 cycles   1.3%
#
# Under 3% of a 627,907-cycle frame. The multiplier only becomes the
# bottleneck at hundreds of vertices -- exactly where a compute array earns
# its place.
#
# 12 edges x 3 words + terminator = 37 words, well inside the 256-word
# command RAM, so there is NO batching here at all.
#
# ======================= FIXED-POINT NOTES =================================
#
# Everything is 8.8: 256 = 1.0. Vertices sit at +/-16.0 = +/-4096.
#
# SCALE 16 IS NOT ARBITRARY. Simulated over a full revolution, scale 20 gave
# py = -3..66 against a 0..63 screen: the cube's body diagonal is sqrt(3) ~
# 1.73x its edge, so the VERTICAL extent binds while the horizontal never
# comes close. Scale 16 gives py = 4..59 -- fills the height, never clips.
#
# OVERFLOW: worst product 4096 x 256 = 1,048,576; two summed is ~2.1M against
# a 32-bit signed limit of 2.1 BILLION. 1023x headroom, so `mul` (low 32 bits)
# is exactly right. Larger coordinates would need mulh.
#
# SHIFT ORDER: sum the products FIRST, then shift once --
#     (x*cos + z*sin) >> 8      not      (x*cos >> 8) + (z*sin >> 8)
# At this scale the difference measures zero, but two roundings is the wrong
# habit and does matter with more chained transforms.
#
# ==================== REGISTER STRATEGY ====================================
#
# Flat: no subroutines, no stack. The register-lifetime bugs in d2 and d3 both
# came from values living across calls.
#
# The vertex loop needs x, y, z and two products live simultaneously. An
# earlier draft held the four MMIO base addresses in registers throughout and
# ran out of scratch, which forced parking values in memory mid-rotation and
# made a mess. The fix: base addresses are CONSTANTS, so they are reloaded
# with `li` where needed rather than held. r9/r10/r12 are only live outside
# the transform loop.
#
# During the vertex loop:
#   r4 sin(ay)  r5 cos(ay)  r6 sin(ax)  r7 cos(ax)   -- loaded once per frame
#   r2 vertex index
#   r1, r11, r13, r14, r15 scratch -- five, which is enough
#
# ------------------------------------------------------------------- MEMORY
# All preloaded from cube_data.hex -- no startup construction.
#
#   0x0000  angle_y      0x0004  angle_x      0x0008  saved input byte
#   0x000C  free-running frame counter (the slow-speed divider)
#   0x0100  8 vertices x (x,y,z), 8.8         (24 words)
#   0x0200  8 projected x (px,py)             (16 words, rewritten each frame)
#   0x0300  12 edges x (a,b)                  (24 words)
#   0x0900  64-entry sine table, 8.8
#
#   cos(a) = sin(a+16), so one table serves both.
#   lookup: addr = 0x0900 + (a & 63)*4

        li   r9,  0x2000
        li   r10, 0x2010
        li   r15, 0x3F
        sw   r15, 0(r9)          # DDRA: LEDs are outputs
        sw   r0,  0(r10)         # DDRB: all inputs
        sw   r0,  0(r0)          # angle_y = 0
        sw   r0,  4(r0)          # angle_x = 0

# ===========================================================================
frame:
        li   r10, 0x2010
        lw   r11, 8(r10)         # PINB
        andi r11, r11, 0xFF
        sw   r11, 8(r0)          # save it; r11 becomes scratch below

        # ---- advance the angles, per B[1:0] --------------------------------
        andi r15, r11, 0x03
        beq  r15, r0, spd_paused
        li   r14, 1
        beq  r15, r14, spd_slow
        li   r14, 2
        beq  r15, r14, spd_norm
        li   r13, 3
        j    have_step
spd_norm:
        li   r13, 1
        j    have_step
spd_slow:
        # Advance every 4th frame using a FREE-RUNNING counter at 0x000C.
        #
        # An earlier version used angle_x's low bits as the divider "so no
        # extra state is needed" -- which deadlocked: angle_x only changes
        # when the angle advances, so if the divider started non-zero the
        # angle never moved and the cube sat still forever. The divider must
        # be independent of the thing it gates.
        lw   r14, 12(r0)
        addi r14, r14, 1
        sw   r14, 12(r0)
        andi r14, r14, 3
        bne  r14, r0, step_zero
        li   r13, 1
        j    have_step
step_zero:
        li   r13, 0
        j    have_step
spd_paused:
        andi r15, r11, 0x10      # B[4] single-steps
        beq  r15, r0, step_zero
        li   r13, 1
have_step:
        andi r15, r11, 0x20      # B[5] reverses
        beq  r15, r0, fwd
        sub  r13, r0, r13
fwd:
        lw   r15, 0(r0)
        add  r15, r15, r13
        andi r15, r15, 63        # wrap to the table size
        sw   r15, 0(r0)

        andi r14, r11, 0x04      # B[2] locks X to zero
        bne  r14, r0, keep_ax
        lw   r14, 4(r0)
        add  r14, r14, r13
        andi r14, r14, 63
        sw   r14, 4(r0)
        j    ax_done
keep_ax:
        sw   r0, 4(r0)
ax_done:

        # ---- load the four trig values ONCE per frame -----------------------
        li   r1, 0x0900
        lw   r15, 0(r0)
        slli r14, r15, 2
        add  r14, r1, r14
        lw   r4, 0(r14)          # sin(ay)
        addi r14, r15, 16
        andi r14, r14, 63
        slli r14, r14, 2
        add  r14, r1, r14
        lw   r5, 0(r14)          # cos(ay)

        lw   r15, 4(r0)
        slli r14, r15, 2
        add  r14, r1, r14
        lw   r6, 0(r14)          # sin(ax)
        addi r14, r15, 16
        andi r14, r14, 63
        slli r14, r14, 2
        add  r14, r1, r14
        lw   r7, 0(r14)          # cos(ax)

# ---------------------------------------------------------------------------
# Transform all 8 vertices into 0x0200.
#
#   x1 =  x*cos(ay) + z*sin(ay)        >> 8
#   z1 = -x*sin(ay) + z*cos(ay)        >> 8
#   y1 =  y*cos(ax) - z1*sin(ax)       >> 8
#
# z after the X rotation is never needed -- the projection is orthographic, so
# it is simply dropped. That saves two multiplies per vertex.
#
#   px = 64 + (x1 >> 8)      py = 32 + (y1 >> 8)
# ---------------------------------------------------------------------------
        li   r2, 0
vtx_loop:
        li   r15, 8
        slt  r15, r2, r15
        beq  r15, r0, vtx_done

        # source at 0x0100 + i*12
        slli r14, r2, 2
        slli r13, r2, 3
        add  r14, r14, r13
        li   r15, 0x0100
        add  r14, r15, r14
        lw   r1,  0(r14)         # x
        lw   r11, 4(r14)         # y
        lw   r13, 8(r14)         # z

        # ---- Y rotation: x1 -------------------------------------------------
        mul  r14, r1, r5         # x*cos(ay)
        mul  r15, r13, r4        # z*sin(ay)
        add  r14, r14, r15
        srai r14, r14, 8         # r14 = x1   (keep)

        # ---- Y rotation: z1 -------------------------------------------------
        mul  r15, r1, r4         # x*sin(ay)
        sub  r15, r0, r15        # -x*sin(ay)
        mul  r13, r13, r5        # z*cos(ay)
        add  r15, r15, r13
        srai r15, r15, 8         # r15 = z1
        # r1 (x) and r13 (z) are now dead

        # ---- X rotation: y1 -------------------------------------------------
        mul  r1,  r11, r7        # y*cos(ax)
        mul  r13, r15, r6        # z1*sin(ax)
        sub  r1, r1, r13
        srai r1, r1, 8           # r1 = y1

        # ---- project and store ----------------------------------------------
        srai r14, r14, 8         # x1 -> pixels
        addi r14, r14, 64        # centre
        srai r1,  r1,  8         # y1 -> pixels
        addi r1,  r1,  32

        slli r13, r2, 3          # i*8
        li   r15, 0x0200
        add  r13, r15, r13
        sw   r14, 0(r13)         # px
        sw   r1,  4(r13)         # py

        addi r2, r2, 1
        j    vtx_loop
vtx_done:

        # ---- clear ------------------------------------------------------------
        li   r8, 0x2140
        li   r15, 2
        sw   r15, 0(r8)
wait_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2
        bne  r15, r0, wait_clr

        # ---- build the display list: 12 edges --------------------------------
        li   r3,  0x3000
        mv   r12, r3
        li   r2, 0
edge_loop:
        li   r15, 12
        slt  r15, r2, r15
        beq  r15, r0, edge_done

        slli r14, r2, 3          # edge i at 0x0300 + i*8
        li   r15, 0x0300
        add  r14, r15, r14
        lw   r13, 0(r14)         # vertex a
        lw   r1,  4(r14)         # vertex b

        li   r15, 0x0200
        slli r13, r13, 3
        add  r13, r15, r13
        lw   r14, 0(r13)         # a.px
        lw   r13, 4(r13)         # a.py

        slli r1, r1, 3
        add  r1, r15, r1
        lw   r11, 0(r1)          # b.px
        lw   r1,  4(r1)          # b.py

        li   r15, 1              # CMD_LINE
        sw   r15, 0(r12)
        addi r12, r12, 4
        slli r13, r13, 12        # pack a: (y<<12)|x
        add  r13, r13, r14
        sw   r13, 0(r12)
        addi r12, r12, 4
        slli r1, r1, 12          # pack b
        add  r1, r1, r11
        sw   r1, 0(r12)
        addi r12, r12, 4

        addi r2, r2, 1
        j    edge_loop
edge_done:
        sw   r0, 0(r12)          # CMD_NOP

        # ---- render -----------------------------------------------------------
        li   r15, 1
        sw   r15, 0(r8)          # CTRL = run

        # ---- vsync -------------------------------------------------------------
        # FRAMES is sampled BEFORE the wait, not after rendering. Sampling
        # afterwards means an overrun makes the wait return immediately and
        # the next frame starts mid-scan -- the likely cause of d3's flicker.
        lw   r15, 8(r8)
wait_vs:
        lw   r13, 8(r8)
        beq  r13, r15, wait_vs

        # ---- LEDs: the Y angle -------------------------------------------------
        li   r9, 0x2000
        lw   r15, 0(r0)
        andi r15, r15, 0x3F
        sw   r15, 4(r9)

        j    frame