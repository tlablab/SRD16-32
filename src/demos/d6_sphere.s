# d6_sphere.s -- spinning wireframe icosphere, 162 vertices / 480 edges
#
# A real icosphere: an icosahedron subdivided twice. Rotated about two axes
# with a fixed-point sine table, back-face culled, and drawn as line segments.
#
# ---------------------------------------------------------------- CONTROLS
#   B[1:0]  speed: 00 paused  01 slow  10 normal  11 fast
#   B[2]    rotate about Y only
#   B[3]    disable culling (draw ALL 480 edges -- see the note below)
#   B[4]    single-step while held (with speed = 00)
#   B[5]    reverse
#
# ================ WHY 162 VERTICES, AND WHY CULLING ========================
#
# Icospheres only come in fixed sizes -- subdividing an icosahedron gives
# 12, 42, 162, 642 vertices. There is no 100-vertex icosphere. 162 is the
# closest usable size above 100.
#
# The binding constraint is NOT cycles, it is INK. On a 128x64 mono panel a
# sphere of radius 28 covers ~2,500 pixels. Drawing all 480 edges puts about
# 2,300 pixels of line into that area -- roughly 80% coverage, which reads as
# a solid blob with no structure at all. Mono has no depth cue to separate
# front from back.
#
# BACK-FACE CULLING fixes it: skip any edge with an endpoint on the far
# hemisphere (rotated z < 0). That leaves ~194 of 480 edges, about 32%
# coverage -- legible, and it gives a genuine depth cue, so you see the front
# of a sphere rather than a transparent wire cage.
#
# B[3] disables culling so the difference is visible on hardware. It is worth
# looking at once.
#
# ------------------------------------------------------------------- BUDGET
#   rotate 162 vertices x 8 muls x 11 cyc = 14,256
#   draw ~194 visible edges x ~123 cyc    = 23,862
#   clear                                 =  8,192
#   ~7 batches x ~40 cyc overhead         =    280
#   TOTAL ~46,600 of 627,907 cycles = 7.4% of a frame
#
# `mul` is 11 cycles on this core, not the 32 often assumed -- the multiplier
# is a 4-step 16x16 partial-product accumulator, not bit-serial. Only `div`
# is bit-serial, at 36.
#
# ==================== THE PACKED-VERTEX TRICK ==============================
#
# Storing projected x, y and z separately would need 162 x 3 = 486 words.
# Instead each projected vertex is stored as ONE word, already in the format
# the GPU wants, with a visibility bit on top:
#
#     bit 24     : visible (rotated z >= 0)
#     bits 23:12 : y
#     bits 11:0  : x
#
# 162 words instead of 486, and drawing an edge needs no repacking at all --
# mask off bit 24 and write the low 24 bits straight to the command RAM.
#
# Edges are packed too: one word each, (b << 8) | a, since both indices are
# under 256. 480 words instead of 960.
#
# ------------------------------------------------------------------- MEMORY
#   0x0000  angle_y   0x0004  angle_x   0x0008  input   0x000C  frame counter
#   0x0100  162 vertices x (x,y,z), 8.8              (486 words)
#   0x0A00  480 edges, packed (b<<8)|a               (480 words)
#   0x1400  64-entry sine table, 8.8                 (64 words)
#   0x1800  162 projected, packed as above           (162 words)
#
#   cos(a) = sin(a+16); lookup addr = 0x1400 + (a & 63)*4
#
# ---------------------------------------------------------------- REGISTERS
#   r1  link (only for flush_batch)   r2  loop index
#   r4  sin(ay)  r5 cos(ay)  r6 sin(ax)  r7 cos(ax)
#   r8  GPU CTRL 0x2140               r12 command cursor
#   r13 primitives in the batch
#   r3, r9, r10, r11, r14, r15  scratch
#
# Base addresses are reloaded with `li` where needed rather than held --
# holding them all leaves too few scratch registers for the rotation, which
# is a mistake that cost time in earlier demos.

        li   r9,  0x2000
        li   r15, 0x3F
        sw   r15, 0(r9)          # DDRA: LEDs
        li   r10, 0x2010
        sw   r0,  0(r10)         # DDRB: inputs
        sw   r0,  0(r0)          # angle_y
        sw   r0,  4(r0)          # angle_x
        sw   r0, 12(r0)          # frame counter

# ===========================================================================
frame:
        li   r10, 0x2010
        lw   r11, 8(r10)
        andi r11, r11, 0xFF
        sw   r11, 8(r0)

        # ---- advance the angles ---------------------------------------------
        andi r15, r11, 0x03
        beq  r15, r0, spd_paused
        li   r14, 1
        beq  r15, r14, spd_slow
        li   r14, 2
        beq  r15, r14, spd_norm
        li   r3, 3
        j    have_step
spd_norm:
        li   r3, 1
        j    have_step
spd_slow:
        # free-running divider at 0x000C -- must be independent of the angle
        # it gates, or it deadlocks
        lw   r14, 12(r0)
        addi r14, r14, 1
        sw   r14, 12(r0)
        andi r14, r14, 3
        bne  r14, r0, step_zero
        li   r3, 1
        j    have_step
step_zero:
        li   r3, 0
        j    have_step
spd_paused:
        andi r15, r11, 0x10
        beq  r15, r0, step_zero
        li   r3, 1
have_step:
        andi r15, r11, 0x20
        beq  r15, r0, fwd
        sub  r3, r0, r3
fwd:
        lw   r15, 0(r0)
        add  r15, r15, r3
        andi r15, r15, 63
        sw   r15, 0(r0)
        andi r14, r11, 0x04
        bne  r14, r0, keep_ax
        lw   r14, 4(r0)
        add  r14, r14, r3
        andi r14, r14, 63
        sw   r14, 4(r0)
        j    ax_done
keep_ax:
        sw   r0, 4(r0)
ax_done:

        # ---- four trig loads, once per frame ---------------------------------
        li   r9, 0x1400
        lw   r15, 0(r0)
        slli r14, r15, 2
        add  r14, r9, r14
        lw   r4, 0(r14)          # sin(ay)
        addi r14, r15, 16
        andi r14, r14, 63
        slli r14, r14, 2
        add  r14, r9, r14
        lw   r5, 0(r14)          # cos(ay)
        lw   r15, 4(r0)
        slli r14, r15, 2
        add  r14, r9, r14
        lw   r6, 0(r14)          # sin(ax)
        addi r14, r15, 16
        andi r14, r14, 63
        slli r14, r14, 2
        add  r14, r9, r14
        lw   r7, 0(r14)          # cos(ax)

# ---------------------------------------------------------------------------
# Transform 162 vertices into packed words at 0x1800.
#
#   x1 =  x*cos(ay) + z*sin(ay)   >> 8
#   z1 = -x*sin(ay) + z*cos(ay)   >> 8
#   y1 =  y*cos(ax) - z1*sin(ax)  >> 8
#   z2 =  y*sin(ax) + z1*cos(ax)  >> 8      <- needed ONLY for culling
#
# d5 dropped z after the X rotation because orthographic projection ignores
# it. Here z2 IS needed: its sign decides visibility.
#
#   packed = (z2 >= 0) << 24 | (py << 12) | px
# ---------------------------------------------------------------------------
        li   r2, 0
vtx_loop:
        li   r15, 162
        slt  r15, r2, r15
        beq  r15, r0, vtx_done

        slli r14, r2, 2
        slli r3, r2, 3
        add  r14, r14, r3        # i*12
        li   r15, 0x0100
        add  r14, r15, r14
        lw   r9,  0(r14)         # x
        lw   r10, 4(r14)         # y
        lw   r11, 8(r14)         # z

        # Y rotation
        mul  r14, r9, r5
        mul  r15, r11, r4
        add  r14, r14, r15
        srai r14, r14, 8         # x1
        mul  r15, r9, r4
        sub  r15, r0, r15
        mul  r3, r11, r5
        add  r15, r15, r3
        srai r15, r15, 8         # z1

        # X rotation
        mul  r9,  r10, r7
        mul  r3,  r15, r6
        sub  r9, r9, r3
        srai r9, r9, 8           # y1
        mul  r10, r10, r6
        mul  r3,  r15, r7
        add  r10, r10, r3
        srai r10, r10, 8         # z2  (culling only)

        # project
        srai r14, r14, 8
        addi r14, r14, 64        # px
        srai r9, r9, 8
        addi r9, r9, 32          # py

        # pack: (vis << 24) | (py << 12) | px
        slli r9, r9, 12
        add  r14, r14, r9
        slt  r10, r10, r0        # z2 < 0 ?
        li   r3, 1
        sub  r10, r3, r10        # visible = !(z2 < 0)
        slli r10, r10, 24
        add  r14, r14, r10

        slli r3, r2, 2
        li   r15, 0x1800
        add  r3, r15, r3
        sw   r14, 0(r3)

        addi r2, r2, 1
        j    vtx_loop
vtx_done:

        # ---- clear -------------------------------------------------------------
        li   r8, 0x2140
        li   r15, 2
        sw   r15, 0(r8)
wait_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2
        bne  r15, r0, wait_clr

        # ---- draw the edges, batching at 85 primitives -------------------------
        li   r3, 0x3000
        mv   r12, r3
        li   r13, 0
        li   r2, 0
edge_loop:
        li   r15, 480
        slt  r15, r2, r15
        beq  r15, r0, edge_done

        slli r14, r2, 2
        li   r15, 0x0A00
        add  r14, r15, r14
        lw   r14, 0(r14)         # packed edge (b<<8)|a
        andi r9, r14, 0xFF       # a
        srli r10, r14, 8         # b
        andi r10, r10, 0xFF

        li   r15, 0x1800
        slli r9, r9, 2
        add  r9, r15, r9
        lw   r9, 0(r9)           # packed vertex a
        slli r10, r10, 2
        add  r10, r15, r10
        lw   r10, 0(r10)         # packed vertex b

        # ---- cull unless B[3] disables it ------------------------------------
        lw   r11, 8(r0)
        andi r11, r11, 0x08
        bne  r11, r0, no_cull
        srli r11, r9, 24         # vis bit of a
        beq  r11, r0, edge_next
        srli r11, r10, 24        # vis bit of b
        beq  r11, r0, edge_next
no_cull:

        # ---- flush if the batch is full ---------------------------------------
        li   r15, 85
        slt  r15, r13, r15
        bne  r15, r0, have_room
        sw   r9,  16(r0)         # park the two vertices across the call
        sw   r10, 20(r0)
        call flush_batch
        lw   r9,  16(r0)
        lw   r10, 20(r0)
have_room:

        li   r15, 1              # CMD_LINE
        sw   r15, 0(r12)
        addi r12, r12, 4
        li   r15, 0x00FFFFFF     # strip the visibility bit
        and  r9, r9, r15
        sw   r9, 0(r12)
        addi r12, r12, 4
        and  r10, r10, r15
        sw   r10, 0(r12)
        addi r12, r12, 4
        addi r13, r13, 1

edge_next:
        addi r2, r2, 1
        j    edge_loop
edge_done:
        call flush_batch

        # ---- vsync --------------------------------------------------------------
        # FRAMES is sampled BEFORE the wait, so an overrun cannot make the wait
        # return immediately and start the next frame mid-scan.
        lw   r15, 8(r8)
wait_vs:
        lw   r14, 8(r8)
        beq  r14, r15, wait_vs

        li   r9, 0x2000
        lw   r15, 0(r0)
        andi r15, r15, 0x3F
        sw   r15, 4(r9)          # angle on the LEDs

        j    frame

# ===========================================================================
# flush_batch -- terminate the list, render, wait, reset the cursor.
# Leaf routine: clobbers r14/r15 only, and r1 is preserved by the caller
# having nothing else in flight.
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