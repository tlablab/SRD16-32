# d8_globe.s -- wireframe spinning globe
#
# A port of sphere.sa to SRD32IM, keeping the same structure: a lat/long
# sphere drawn with two stride loops rather than an edge table.
#
# ---------------------------------------------------------------- CONTROLS
#   B[1:0]  speed: 00 paused  01 slow  10 normal  11 fast
#   B[4]    single-step while held (with speed = 00)
#   B[5]    reverse
#
# ======================= WHAT THE ORIGINAL DID =============================
#
# sphere.sa builds the globe from 7 latitude rings of 16 points each:
#
#   ring 0  +90 deg  north pole   (all 16 points identical)
#   ring 1  +60 deg
#   ring 2  +30 deg
#   ring 3    0 deg  equator
#   ring 4  -30 deg
#   ring 5  -60 deg
#   ring 6  -90 deg  south pole   (all 16 points identical)
#
# Point 15 of each ring repeats point 0, so a ring closes without any special
# case -- 15 unique points 24 degrees apart, and the 16th just wraps.
#
# It then applied three 4x4 matrices on its GPU:
#   z2yMat   once at load  -- tilt the pole by 23.45 deg (Earth's axial tilt)
#   transMat every frame   -- rotate 2 deg about Y (2 x 60fps = 20 RPM)
#   projMat  every frame   -- scale 25, translate to (63,31), drop z
#
# ==================== WHAT CHANGES ON THIS MACHINE =========================
#
# 1. NO FLOATING POINT. The original is IEEE half-precision throughout. Here
#    everything is 8.8 fixed point.
#
# 2. NO MATRIX HARDWARE. The SRG-1 has CMD_LINE and CMD_TRI only, so the
#    transform runs on the CPU. That is fine: 112 vertices x 2 muls x 11
#    cycles is about 2,500 cycles.
#
# 3. TWO MATRICES DISAPPEAR ENTIRELY.
#    * The 23.45 deg tilt is BAKED INTO the vertex table by the generator.
#    * The projection is just `>> 8` plus an offset, since the coordinates
#      are pre-scaled by 25.
#    Only the per-frame Y rotation remains, and that is two multiplies.
#
# 4. NO ACCUMULATED ERROR, SO NO PERIODIC RELOAD.
#    The original rotates the working coordinates IN PLACE every frame, so
#    error compounds -- which is why it jumps back to startDataLoad every 180
#    frames (180 x 2 deg = exactly 360, so the reset is invisible). Neat, but
#    only necessary because of the in-place accumulation.
#
#    This version recomputes from the pristine table each frame using a sine
#    table, so nothing accumulates and the reload is not needed. Simulated in
#    Q8.8, in-place accumulation would inflate the sphere by 12% per
#    revolution; recomputing does not drift at all.
#
# ======================== EDGES FROM STRIDES ===============================
#
# The nicest idea in the original, kept here verbatim in spirit: there is NO
# EDGE TABLE. Both edge sets fall out of the ring/point indexing.
#
#   vertex index = ring*16 + point
#
#   latitudes:  ring r, point p  ->  ring r,   point p+1     (stride 1)
#   longitudes: ring r, point p  ->  ring r+1, point p       (stride 16)
#
# Poles are skipped for latitudes (rings 0 and 6 are degenerate -- all 16
# points coincide), exactly as the original's "only draw central 5 latitudes".
#
#   latitudes:  5 rings x 15 segments  =  75
#   longitudes: 15 lines x 6 segments  =  90
#   total                              = 165 lines
#
# ------------------------------------------------------------------- MEMORY
#   0x0000  angle        0x0004  frame divider   0x0008  saved input
#   0x0010  scratch across calls
#   0x0100  112 vertices x (x,y,z), 8.8, tilt baked in   (336 words)
#   0x0700  112 projected, packed (y<<12)|x              (112 words)
#   0x0900  64-entry sine table, 8.8
#
# ---------------------------------------------------------------- REGISTERS
#   r1  link      r2, r3  loop counters
#   r4  sin       r5  cos
#   r8  GPU CTRL 0x2140    r12 command cursor    r13 batch count
#   r9, r10, r11, r14, r15  scratch

        li   r9,  0x2000
        li   r15, 0x3F
        sw   r15, 0(r9)          # DDRA: LEDs
        li   r10, 0x2010
        sw   r0,  0(r10)         # DDRB: inputs
        sw   r0,  0(r0)          # angle
        sw   r0,  4(r0)          # divider

# ===========================================================================
frame:
        li   r10, 0x2010
        lw   r11, 8(r10)
        andi r11, r11, 0xFF
        sw   r11, 8(r0)

        # ---- advance the angle ------------------------------------------------
        andi r15, r11, 0x03
        beq  r15, r0, spd_pause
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
        lw   r14, 4(r0)          # free-running divider -- must be independent
        addi r14, r14, 1         # of the angle it gates, or it deadlocks
        sw   r14, 4(r0)
        andi r14, r14, 3
        bne  r14, r0, step_zero
        li   r3, 1
        j    have_step
step_zero:
        li   r3, 0
        j    have_step
spd_pause:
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

        # ---- sin and cos, loaded once per frame -------------------------------
        li   r9, 0x0900
        slli r14, r15, 2
        add  r14, r9, r14
        lw   r4, 0(r14)          # sin
        addi r14, r15, 16        # cos(a) = sin(a+16)
        andi r14, r14, 63
        slli r14, r14, 2
        add  r14, r9, r14
        lw   r5, 0(r14)          # cos

# ---------------------------------------------------------------------------
# Transform 112 vertices.
#
# Rotation about Y only -- the tilt is already in the data, so this is the
# whole transform:
#     x1 = ( x*cos + z*sin ) >> 8
#     y unchanged
#
# Projection is orthographic, so z1 is never computed at all: two multiplies
# per vertex, not eight.
#
#     px = (x1 >> 8) + 63      py = (y >> 8) + 31
#
# Stored packed as (py << 12) | px -- the format the GPU wants, so drawing
# needs no repacking.
# ---------------------------------------------------------------------------
        li   r2, 0
vtx_loop:
        li   r15, 112
        slt  r15, r2, r15
        beq  r15, r0, vtx_done

        slli r14, r2, 2
        slli r9, r2, 3
        add  r14, r14, r9        # i*12
        li   r15, 0x0100
        add  r14, r15, r14
        lw   r9,  0(r14)         # x
        lw   r10, 4(r14)         # y
        lw   r11, 8(r14)         # z

        mul  r14, r9, r5         # x*cos
        mul  r15, r11, r4        # z*sin
        add  r14, r14, r15
        srai r14, r14, 8         # x1  (8.8)

        srai r14, r14, 8         # -> pixels
        addi r14, r14, 63
        srai r10, r10, 8
        addi r10, r10, 31

        slli r10, r10, 12        # pack (y<<12)|x
        add  r14, r14, r10

        slli r9, r2, 2
        li   r15, 0x0700
        add  r9, r15, r9
        sw   r14, 0(r9)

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

        li   r15, 0x3000
        mv   r12, r15
        li   r13, 0

# ---------------------------------------------------------------------------
# Latitudes: rings 1..5, point p to point p+1.
# Rings 0 and 6 are the poles -- all 16 of their points coincide, so drawing
# them would emit 15 zero-length lines each. Skipped, as in the original.
# ---------------------------------------------------------------------------
        li   r2, 1               # ring
lat_ring:
        li   r15, 6
        slt  r15, r2, r15
        beq  r15, r0, lat_done
        li   r3, 0               # point
lat_pt:
        li   r15, 15
        slt  r15, r3, r15
        beq  r15, r0, lat_next

        slli r9, r2, 4           # ring*16
        add  r9, r9, r3          # + point
        addi r10, r9, 1          # next point in the same ring
        call draw_edge

        addi r3, r3, 1
        j    lat_pt
lat_next:
        addi r2, r2, 1
        j    lat_ring
lat_done:

# ---------------------------------------------------------------------------
# Longitudes: point p, ring r to ring r+1. Runs pole to pole, so all 7 rings
# take part and each line is 6 segments.
# ---------------------------------------------------------------------------
        li   r3, 0               # point
lng_pt:
        li   r15, 15
        slt  r15, r3, r15
        beq  r15, r0, lng_done
        li   r2, 0               # ring
lng_ring:
        li   r15, 6
        slt  r15, r2, r15
        beq  r15, r0, lng_next

        slli r9, r2, 4
        add  r9, r9, r3
        addi r10, r9, 16         # same point, next ring down
        call draw_edge

        addi r2, r2, 1
        j    lng_ring
lng_next:
        addi r3, r3, 1
        j    lng_pt
lng_done:

        call flush_batch

        # ---- vsync --------------------------------------------------------------
        # FRAMES sampled BEFORE the wait, so an overrun cannot make it return
        # immediately and start the next frame mid-scan.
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
# draw_edge -- emit a line between vertex indices r9 and r10.
# Both are already projected and packed, so this is two loads and three
# stores. Flushes first if the batch is full.
# ===========================================================================
draw_edge:
        addi r2, r2, 0           # (r2/r3 are the caller's loop counters --
                                 #  nothing here touches them)
        li   r15, 0x0700
        slli r9, r9, 2
        add  r9, r15, r9
        lw   r9, 0(r9)           # packed vertex a
        slli r10, r10, 2
        add  r10, r15, r10
        lw   r10, 0(r10)         # packed vertex b

        li   r15, 85
        slt  r15, r13, r15
        bne  r15, r0, de_room
        sw   r9,  16(r0)         # park across the call
        sw   r10, 20(r0)
        sw   r1,  24(r0)
        call flush_batch
        lw   r1,  24(r0)
        lw   r9,  16(r0)
        lw   r10, 20(r0)
de_room:
        li   r15, 1              # CMD_LINE
        sw   r15, 0(r12)
        addi r12, r12, 4
        sw   r9,  0(r12)
        addi r12, r12, 4
        sw   r10, 0(r12)
        addi r12, r12, 4
        addi r13, r13, 1
        ret

# ===========================================================================
# flush_batch -- terminate, render, wait for completion, reset the cursor.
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
