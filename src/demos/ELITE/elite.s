# =============================================================================
# elite.s -- complete program, ready to assemble
#
# main.s + flight.s + viewport.s, concatenated IN THAT ORDER.
#
# ORDER MATTERS AND FAILS SILENTLY IF WRONG. The CPU starts at PC 0, so main.s
# must come first. Put flight.s first and the machine begins executing the
# middle of a subroutine -- it will not crash, it will just do something
# inexplicable.
#
#     python3 assembler.py elite.s > elite_imem.hex
#
# The DATA image is separate and also required: font6x8.hex merged with
# game_data.hex. build.py produces it as elite_dmem.hex and refuses to build
# if two tables overlap -- an overlap corrupts one with the other and shows up
# as scrambled glyphs or absurd prices rather than an obvious failure.
#
#     `define SRD16_IMEM_FILE "elite_imem.hex"
#     `define SRD16_DMEM_FILE "elite_dmem.hex"
#
# ============================ CALLING CONVENTION =============================
#
# There is NO callee-saved register convention in this project. A subroutine
# may clobber anything except r1 (link) and r2 (stack), which it saves itself.
#
# main.s therefore RELOADS all three of its base pointers -- r8 (GPU), r9
# (port A), r10 (port B) -- after EVERY call, uniformly. Two separate bugs
# came from assuming otherwise:
#
#   * r8 held the object loop counter after render_objects, so the GPU
#     doorbell went to dmem address 16 instead of 0x2140. Panel blank.
#   * r10 held a projected-vertex pointer, so the next frame read PINB from
#     the PROJ table. First frame fine, every frame after it saw garbage --
#     controls dead, thrust drifting on its own.
#
# Reloading all three every time is six instructions per frame against a
# 627,907-cycle budget. Reasoning about which callee preserves what is not
# worth the cycles it saves.
#
# ---------------------------------------------------------------- CONTROLS
# Port B, PINB at 0x2018. Buttons are ACTIVE LOW (switches to ground with
# PULL_MODE=UP), confirmed with btntest.s: all six LEDs lit at rest means the
# pins idle high.
#
#   B[0] pitch up    B[2] roll left    B[4] thrust up
#   B[1] pitch down  B[3] roll right   B[5] thrust down
#
# --------------------------------------------------------------- MEMORY MAP
#   imem  0x0000  this program
#   dmem  0x0400  font, 95 glyphs                       760 bytes
#         0x0740  syllable table                         64
#         0x0800  commodity table                        80
#         0x0900  orientation / speed / frame counter
#         0x0A00  object table, 16 x 8 words
#         0x0C00  projected vertices + scratch
#         0x0D00  ship models
#         0x0FF0  stack top
#
# NOTE most of those exceed the 12-bit signed load/store immediate (max 2047),
# and the assembler TRUNCATES an out-of-range offset SILENTLY. Base registers
# are used throughout for that reason.
# =============================================================================


# ===========================================================================
# ==== main.s ============================================================
# ===========================================================================

# main.s -- frame loop
#
# Ties flight.s and viewport.s together into something you can fly. First
# program in this project to run the whole chain: input -> orientation ->
# world-to-view -> projection -> GPU -> panel.
#
# ---------------------------------------------------------------- CONTROLS
# Port B, read via PINB at 0x2018.
#
#   B[0]  pitch up          B[1]  pitch down
#   B[2]  roll left         B[3]  roll right
#   B[4]  thrust up         B[5]  thrust down
#
# LEDs (port A) show speed, so you can tell the loop is alive with the panel
# dark.
#
# ======================= THE TWO RULES, BUILT IN ============================
#
# 1. TARGET IS A LEVEL. Changing it while the raster core is still consuming a
#    display list redirects the REMAINDER of that list to the other panel --
#    on hardware that showed as erratic dashes on the HUD and a juddering
#    viewport. So every panel switch goes through set_target, which waits for
#    the previous render to finish FIRST. One routine, so it cannot be
#    forgotten at a call site.
#
# 2. SAMPLE FRAMES BEFORE RINGING THE DOORBELL. Sampling afterwards means an
#    overrunning render finds FRAMES already advanced, so the vsync wait
#    returns immediately and the next frame starts mid-scan. That was d3's
#    flicker and t9's judder.
#
# ------------------------------------------------------------------- MEMORY
#   0x0900  ORIENT / SPEED / FRAMECNT      (flight.s)
#   0x0A00  OBJECTS, 16 x 8 words          (viewport.s)
#   0x0C00  PROJ / scratch                 (viewport.s)
#   0x0D00  ship models                    (data image)
#   0x0FF0  stack top
#
# NOTE every one of those addresses exceeds the 12-bit signed store immediate
# (max 2047), and the assembler TRUNCATES an out-of-range offset SILENTLY.
# Base registers are used throughout for that reason, not for style.

        li   r2,  0x0FF0         # stack

        # ================== CALLING CONVENTION ==============================
        #
        # r8/r9/r10 are NOT preserved across calls. flight_update uses r8 for
        # its speed value; render_objects uses r8 as the object loop counter
        # and r9 as the object pointer; to_view uses r8/r9 as its source and
        # destination pointers.
        #
        # An earlier version of this file set them once and commented "held
        # for the whole program". That convention does not exist -- nothing in
        # flight.s or viewport.s ever promised to preserve them. The result
        # was that after `call render_objects`, r8 held 16 rather than 0x2140,
        # so `sw r15, 0(r8)` wrote the GPU doorbell to dmem address 16. The
        # GPU was never triggered and the panel stayed blank.
        #
        # They are therefore RELOADED after every call below. Six instructions
        # per frame, against a frame budget of 627,907 cycles.
        li   r8,  0x2140         # GPU base
        li   r9,  0x2000         # port A
        li   r10, 0x2010         # port B

        li   r15, 0x3F
        sw   r15, 0(r9)          # DDRA: LEDs are outputs
        sw   r0,  0(r10)         # DDRB: all inputs

        call flight_init
        call init_hud_strings
        li   r8,  0x2140         # reload: callees clobber r8/r9/r10
        li   r9,  0x2000
        li   r10, 0x2010

        # ---- place three ships ahead of the player -------------------------
        li   r14, 0x0A00
        li   r15, 0x00140000     # 20.0 ahead
        sw   r0,  0(r14)
        sw   r0,  4(r14)
        sw   r15, 8(r14)
        sw   r0,  12(r14)        # model 0
        li   r15, 1
        sw   r15, 16(r14)        # active

        addi r14, r14, 32
        li   r15, 0x000C0000     # 12.0 right
        sw   r15, 0(r14)
        li   r15, 0x00050000     # 5.0 up
        sw   r15, 4(r14)
        li   r15, 0x00230000     # 35.0 ahead
        sw   r15, 8(r14)
        sw   r0,  12(r14)
        li   r15, 1
        sw   r15, 16(r14)

        addi r14, r14, 32
        li   r15, -0x000A0000    # 10.0 left
        sw   r15, 0(r14)
        li   r15, -0x00040000    # 4.0 down
        sw   r15, 4(r14)
        li   r15, 0x00320000     # 50.0 ahead
        sw   r15, 8(r14)
        sw   r0,  12(r14)
        li   r15, 1
        sw   r15, 16(r14)

# ===========================================================================
frame:
        lw   r11, 8(r10)         # PINB
        andi r11, r11, 0xFF

        # ---- BUTTONS ARE ACTIVE LOW ----------------------------------------
        # Switches to ground with PULL_MODE=UP, so an UNPRESSED button reads 1.
        #
        # Without this inversion PINB reads 0xFF at rest, which asserts every
        # control at once: pitch up AND down, roll left AND right, thrust up
        # AND down. The mapping below applies each pair in order so the second
        # wins, giving a constant tumble and thrust = -1 -- speed clamps to
        # zero, the LEDs stay dark, and pressing a button changes nothing
        # because it is already active. That was the observed behaviour.
        #
        # Gowin pull-ups are STATIC .cst attributes (IO_PORT "gpio_b[0]"
        # PULL_MODE=UP;) -- they cannot be enabled from software, so this
        # inversion is the only place the polarity can be handled.
        xori r11, r11, 0xFF

        # ---- map buttons to -1 / 0 / +1 ------------------------------------
        li   r4, 0               # pitch
        andi r15, r11, 0x01
        beq  r15, r0, fr_p1
        li   r4, 1
fr_p1:
        andi r15, r11, 0x02
        beq  r15, r0, fr_p2
        li   r4, -1
fr_p2:
        li   r5, 0               # roll
        andi r15, r11, 0x04
        beq  r15, r0, fr_r1
        li   r5, 1
fr_r1:
        andi r15, r11, 0x08
        beq  r15, r0, fr_r2
        li   r5, -1
fr_r2:
        li   r6, 0               # thrust
        andi r15, r11, 0x10
        beq  r15, r0, fr_t1
        li   r6, 1
fr_t1:
        andi r15, r11, 0x20
        beq  r15, r0, fr_t2
        li   r6, -1
fr_t2:
        call flight_update

        # ---- move the world past the player --------------------------------
        # Without this, speed is tracked and shown on the LEDs but NOTHING
        # EVER MOVES. That was the "thrust does nothing" symptom -- the
        # routine simply did not exist in the assembly, only in flight.py.
        call advance_world

        li   r8,  0x2140         # reload after the calls
        li   r9,  0x2000
        li   r10, 0x2010

        # ---- select the viewport panel (waits for any in-flight render) ----
        li   r4, 0
        call set_target
        li   r8,  0x2140         # uniform reload after EVERY call, so no
        li   r9,  0x2000         # future edit has to reason about which
        li   r10, 0x2010         # callee preserves what

        # ---- clear ----------------------------------------------------------
        li   r15, 2
        sw   r15, 0(r8)
fr_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2         # clr_busy, reported for the SELECTED panel
        bne  r15, r0, fr_clr

        # ---- build the display list -----------------------------------------
        call render_objects      # leaves the cursor in r12, count in r13
        # ALL THREE bases must be reloaded. render_objects uses r8 as the
        # object index, r9 as the object pointer AND r10 as the model base.
        #
        # An earlier fix reloaded only r8 and r9. r10 was left holding a
        # pointer into the projected-vertex table, so the NEXT frame's
        # `lw r11, 8(r10)` read PROJ data instead of PINB -- the first frame
        # worked and every frame after it saw garbage that changed as the
        # ships moved. Symptom: controls dead, thrust drifting on its own.
        li   r8,  0x2140
        li   r9,  0x2000
        li   r10, 0x2010

        sw   r0, 0(r12)          # CMD_NOP terminates the list

        # ---- sample FRAMES BEFORE the doorbell, per rule 2 -------------------
        lw   r14, 8(r8)

        li   r15, 1
        sw   r15, 0(r8)          # CTRL = run

        # ---- LEDs: current speed --------------------------------------------
        li   r15, 0x0900
        lw   r15, 36(r15)        # SPEED, Q16.16
        srli r15, r15, 10        # 0..0x8000 -> 0..32, a visible bar
        andi r15, r15, 0x3F
        sw   r15, 4(r9)

        # ---- HUD every 8th frame, about 5 fps -------------------------------
        # Text does not need 43 fps, and on separate I2C buses the panels
        # transfer concurrently -- so drawing it less often simply keeps HUD
        # renders from competing with the viewport for GPU time. 200 ms of
        # latency on a speed readout is imperceptible.
        #
        # draw_hud handles the panel switch itself, waiting for the viewport
        # render to COMPLETE before flipping TARGET, and switching back before
        # it returns.
        li   r15, 0x0900
        lw   r15, 40(r15)        # FRAMECNT, maintained by flight_update
        andi r15, r15, 0x07
        bne  r15, r0, fr_nohud
        call draw_hud
        li   r8,  0x2140
        li   r9,  0x2000
        li   r10, 0x2010
fr_nohud:

        # ---- wait for vsync against the pre-sampled count -------------------
fr_vs:
        lw   r15, 8(r8)
        beq  r15, r14, fr_vs
        j    frame

# ===========================================================================
# set_target -- switch the GPU's destination panel. r4 = 0 viewport, 1 HUD.
#
# WAITS FOR ANY IN-FLIGHT RENDER TO COMPLETE FIRST. TARGET is a level, so
# flipping it mid-render sends the tail of the current display list to the
# wrong panel. Doing the wait inside this routine rather than at each call
# site is the whole point -- it is a rule that cannot be forgotten.
#
# Clobbers r15 only.
# ===========================================================================
set_target:
        lw   r15, 4(r8)
        andi r15, r15, 1         # idle
        bne  r15, r0, st_switch  # already idle: safe to switch now
st_wait:
        lw   r15, 4(r8)
        andi r15, r15, 1
        beq  r15, r0, st_wait    # spin until the render finishes
st_switch:
        sw   r4, 12(r8)          # TARGET
        ret


# ===========================================================================
# ==== flight.s ==========================================================
# ===========================================================================

# flight.s -- player orientation and flight model
#
# The player sits at the origin; the world moves past. Orientation is a 3x3
# matrix in Q16.16 that transforms world space to view space.
#
# ===================== WHY Q16.16 AND NOT Q8.8 ==============================
#
# Everything else 3D in this project is Q8.8. Orientation cannot be, because
# it ACCUMULATES: every frame multiplies the matrix by a small rotation, so
# rounding error compounds instead of cancelling.
#
# Measured with continuous pitch+roll at ~1.7 deg/frame:
#
#     Q8.8    orthonormality error 0.28 after 1.2 SECONDS   unusable
#     Q12.12  0.28 after 12 seconds                          still bad
#     Q16.16  0.14 after 93 seconds                          borderline
#     Q16.16 + Gram-Schmidt every 16 frames: ~7e-4 FOREVER   solved
#
# The Q8.8 failure is not subtle: cos(0.03) = 0.99955 rounds to exactly 1.0
# in Q8.8, so every rotation slightly INFLATES the matrix.
#
# ================= RE-ORTHONORMALISATION WITHOUT sqrt =======================
#
# Gram-Schmidt needs 1/sqrt(n). There is no sqrt and div costs 36 cycles. But
# the matrix is always NEARLY orthonormal, so n stays near 1 and the
# first-order expansion is exact enough:
#
#     1/sqrt(n) ~= (3 - n) / 2
#
# Within 1% of unity that is accurate to 4e-5, far below Q16.16 resolution --
# and renormalising every 16 frames keeps n inside that band by construction.
# One multiply and a shift. Row 2 comes from a CROSS PRODUCT rather than
# normalisation, which makes the result a true rotation matrix by
# construction rather than by approximation.
#
# ================ Q16.16 MULTIPLY NEEDS 64 BITS =============================
#
# 1.0 * 1.0 in Q16.16 is 65536 * 65536 = 2^32, which OVERFLOWS a signed 32-bit
# result. Q8.8 never hit this (256*256 = 65,536) but Q16.16 sits right at the
# boundary, so every multiply here needs mul AND mulh:
#
#     q_mul(a,b) = (hi << 16) | (lo >>> 16)
#
# with lo = mul(a,b), hi = mulh(a,b). Verified over 200,000 random pairs.
#
# This depends on mulh being correctly SIGNED, which was one of the two bugs
# fixed in multiplier.sv -- without that fix every rotation with a negative
# component would be wrong.
#
# ------------------------------------------------------------------- MEMORY
#   0x0900  ORIENT     3x3 matrix, Q16.16, row-major (9 words)
#   0x0924  SPEED      world units per frame
#   0x0928  FRAMECNT   drives the renormalisation interval
#   0x092C  TMP        3x3 scratch for the matrix product (9 words)
#
# ---------------------------------------------------------------- REGISTERS
#   r1 link, r2 stack
#   r4, r5  q_mul arguments / result
#   r6..r15 scratch

# ===========================================================================
# OPTION A: q_mul IS INLINED, NOT CALLED
#
# The first version had q_mul as a subroutine. It measured 1,524 bytes against
# a 500-byte budget, and 36% of its instructions were load/store -- because
# q_mul clobbers r4/r6/r7, so every caller PARKED its accumulator and loop
# counters in memory around each call.
#
# That parking existed because of the CALL, not the multiply. Inlined, the
# accumulator stays in a register and the parking disappears entirely. The
# result is both SMALLER and FASTER (no call/ret per multiply, and
# mat_mul_rot runs twice per frame).
#
# The inline body is five instructions, clobbering r4, r6, r7:
#
#       mul  r6, r4, r5          low 32
#       mulh r7, r4, r5          high 32, SIGNED
#       srli r6, r6, 16          LOGICAL -- the low half is a bit pattern
#       slli r7, r7, 16
#       or   r4, r7, r6          r4 = (r4 * r5) >> 16
#
# Register convention that makes this work with no spills:
#       r4, r5   multiply operands, r4 = result
#       r6, r7   multiply scratch
#       r8..r11  loop counters and accumulator -- NEVER touched by the multiply
#       r12..r15 address arithmetic
# ===========================================================================

# ===========================================================================
# q_mul -- kept for callers outside the hot path. Same maths as the inline
# body above.
# ===========================================================================
q_mul:
        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6
        ret

# ===========================================================================
# flight_init -- identity orientation, zero speed.
# ===========================================================================
flight_init:
        li   r6, 0x0900
        li   r7, 0x00010000      # 1.0 in Q16.16
        sw   r7, 0(r6)
        sw   r0, 4(r6)
        sw   r0, 8(r6)
        sw   r0, 12(r6)
        sw   r7, 16(r6)
        sw   r0, 20(r6)
        sw   r0, 24(r6)
        sw   r0, 28(r6)
        sw   r7, 32(r6)
        sw   r0, 36(r6)          # SPEED
        sw   r0, 40(r6)          # FRAMECNT
        ret

# ===========================================================================
# mat_mul_rot -- ORIENT = TMP * ORIENT, into RESULT then copied back.
#
# NOTE THE ORDER: TMP on the LEFT. That makes the rotation BODY-RELATIVE.
#
# It was originally ORIENT * TMP, which applies the rotation to the world
# before the view transform -- i.e. in WORLD space. The effect on hardware was
# that after rolling, a pitch input moved things sideways on screen instead of
# vertically, because pitch stayed bolted to the world's horizontal axis.
# Putting TMP on the left makes R act in the ship's own frame.
#
# 27 multiplies, all inlined. The accumulator lives in r11 for the whole inner
# loop -- in the called version it was written to and read from memory on
# every one of those 27 iterations.
# ===========================================================================
mat_mul_rot:
        addi r2, r2, -4
        sw   r1, 0(r2)

        li   r8, 0               # i
mm_i:
        li   r12, 3
        slt  r12, r8, r12
        beq  r12, r0, mm_done
        li   r9, 0               # j
mm_j:
        li   r12, 3
        slt  r12, r9, r12
        beq  r12, r0, mm_i_next

        li   r10, 0              # k
        li   r11, 0              # accumulator -- stays in a REGISTER
mm_k:
        li   r12, 3
        slt  r12, r10, r12
        beq  r12, r0, mm_store

        slli r12, r8, 1          # TMP[i][k]   -- LEFT operand
        add  r12, r12, r8
        add  r12, r12, r10
        slli r12, r12, 2
        li   r13, 0x092C
        add  r12, r13, r12
        lw   r4, 0(r12)

        slli r12, r10, 1         # ORIENT[k][j] -- RIGHT operand
        add  r12, r12, r10
        add  r12, r12, r9
        slli r12, r12, 2
        li   r13, 0x0900
        add  r12, r13, r12
        lw   r5, 0(r12)

        mul  r6, r4, r5          # --- inline q_mul ---
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6

        add  r11, r11, r4        # accumulate in place, no memory traffic
        addi r10, r10, 1
        j    mm_k
mm_store:
        slli r12, r8, 1
        add  r12, r12, r8
        add  r12, r12, r9
        slli r12, r12, 2
        li   r13, 0x0950         # RESULT, so the source stays intact
        add  r12, r13, r12
        sw   r11, 0(r12)

        addi r9, r9, 1
        j    mm_j
mm_i_next:
        addi r8, r8, 1
        j    mm_i
mm_done:
        li   r12, 0x0950
        li   r13, 0x0900
        li   r8, 0
mm_cp:
        li   r14, 9
        slt  r14, r8, r14
        beq  r14, r0, mm_cp_end
        slli r14, r8, 2
        add  r15, r12, r14
        lw   r11, 0(r15)
        add  r15, r13, r14
        sw   r11, 0(r15)
        addi r8, r8, 1
        j    mm_cp
mm_cp_end:
        lw   r1, 0(r2)
        addi r2, r2, 4
        ret

# ===========================================================================
# vec_dot -- Q16.16 dot product of the 3-vectors at r4 and r5. Result in r4.
# Accumulator in r11, pointers in r8/r9 -- nothing spills.
# ===========================================================================
vec_dot:
        mv   r8, r4
        mv   r9, r5
        li   r11, 0
        li   r10, 0
vd_loop:
        li   r12, 3
        slt  r12, r10, r12
        beq  r12, r0, vd_done
        slli r12, r10, 2
        add  r13, r8, r12
        lw   r4, 0(r13)
        add  r13, r9, r12
        lw   r5, 0(r13)

        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6

        add  r11, r11, r4
        addi r10, r10, 1
        j    vd_loop
vd_done:
        mv   r4, r11
        ret

# ===========================================================================
# vec_norm -- normalise the 3-vector at r4 in place.
#
#     n   = dot(v, v)
#     inv = (3.0 - n) / 2          first-order 1/sqrt(n), valid near n = 1
#     v   = v * inv
#
# No sqrt, no divide. Correct only because the caller renormalises often
# enough that n never strays far from 1.0 -- every 16 frames keeps it inside
# 1%, where the approximation is accurate to 4e-5.
# ===========================================================================
vec_norm:
        addi r2, r2, -4
        sw   r1, 0(r2)
        mv   r14, r4             # keep the pointer in a register the
        mv   r5, r4              # multiply never touches
        call vec_dot
        li   r12, 0x00030000     # 3.0
        sub  r4, r12, r4
        srai r15, r4, 1          # inv, held in r15

        li   r10, 0
vn_loop:
        li   r12, 3
        slt  r12, r10, r12
        beq  r12, r0, vn_done
        slli r12, r10, 2
        add  r13, r14, r12
        lw   r4, 0(r13)
        mv   r5, r15

        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6

        sw   r4, 0(r13)
        addi r10, r10, 1
        j    vn_loop
vn_done:
        lw   r1, 0(r2)
        addi r2, r2, 4
        ret

# ===========================================================================
# reorthonormalise -- Gram-Schmidt on ORIENT.
#
#     row0 = normalise(row0)
#     row1 = normalise(row1 - dot(row1,row0)*row0)
#     row2 = cross(row0, row1)          <- true rotation BY CONSTRUCTION
#
# Deriving row2 from a cross product rather than a third normalisation makes
# the result an exact rotation matrix rather than merely a nearly-orthonormal
# one, and costs less.
# ===========================================================================
reorthonormalise:
        addi r2, r2, -4
        sw   r1, 0(r2)

        li   r4, 0x0900
        call vec_norm

        li   r4, 0x090C
        li   r5, 0x0900
        call vec_dot
        mv   r15, r4             # d stays in a register

        li   r10, 0
ro_sub:
        li   r12, 3
        slt  r12, r10, r12
        beq  r12, r0, ro_sub_done
        slli r12, r10, 2
        li   r13, 0x0900
        add  r13, r13, r12
        lw   r4, 0(r13)
        mv   r5, r15

        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6

        slli r12, r10, 2
        li   r13, 0x090C
        add  r13, r13, r12
        lw   r5, 0(r13)
        sub  r5, r5, r4
        sw   r5, 0(r13)
        addi r10, r10, 1
        j    ro_sub
ro_sub_done:
        li   r4, 0x090C
        call vec_norm

        # row2 = cross(row0, row1), fully unrolled -- three components, two
        # multiplies each. A loop would need modular index arithmetic that
        # costs more than the six inlined multiplies it saves.
        #
        # NOTE the destination is reached via a REGISTER BASE (r10), not an
        # absolute offset from r0. Store immediates are 12-bit SIGNED, so the
        # obvious `sw r11, 0x0918(r0)` is out of range at 2328 -- and the
        # assembler truncates it SILENTLY rather than erroring, writing row 2
        # to the wrong address. That cost a debugging round here.
        li   r14, 0x0900         # row0
        li   r15, 0x090C         # row1
        li   r10, 0x0918         # row2 destination

        lw   r4, 4(r14)          # x = a1*b2 - a2*b1
        lw   r5, 8(r15)
        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r11, r7, r6
        lw   r4, 8(r14)
        lw   r5, 4(r15)
        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6
        sub  r11, r11, r4
        sw   r11, 0(r10)

        lw   r4, 8(r14)          # y = a2*b0 - a0*b2
        lw   r5, 0(r15)
        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r11, r7, r6
        lw   r4, 0(r14)
        lw   r5, 8(r15)
        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6
        sub  r11, r11, r4
        sw   r11, 4(r10)

        lw   r4, 0(r14)          # z = a0*b1 - a1*b0
        lw   r5, 4(r15)
        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r11, r7, r6
        lw   r4, 4(r14)
        lw   r5, 0(r15)
        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6
        sub  r11, r11, r4
        sw   r11, 8(r10)

        lw   r1, 0(r2)
        addi r2, r2, 4
        ret

# ===========================================================================
# flight_update -- one frame of flight.
#
#   in  r4 = pitch (-1/0/+1), r5 = roll (-1/0/+1), r6 = thrust (-1/0/+1)
#
# Renormalises every 16 frames. That interval is not arbitrary: measured
# error holds at ~7e-4 indefinitely at 16, while never renormalising reaches
# 2.9 after 1000 seconds.
# ===========================================================================
# Rotation rate constants, Q16.16. The assembler has no constant syntax, so
# these are inlined below -- but they are NOT to be eyeballed. Hand-writing
# them the first time put cos 14 LSB too HIGH, which would have reintroduced
# precisely the inflation failure this whole design exists to avoid: a cos
# greater than the true value makes every rotation grow the matrix.
#
#   sin(0.03) = 0.029995500 -> 0x07AE
#   cos(0.03) = 0.999550034 -> 0xFFE3
#
# Regenerate with:  int(round(math.sin(rate) * 65536))
#
# MAX_SPEED 40, ACCEL 2.

flight_update:
        addi r2, r2, -16
        sw   r1, 0(r2)
        sw   r4, 4(r2)
        sw   r5, 8(r2)
        sw   r6, 12(r2)

        # ---- pitch: rotation about X ---------------------------------------
        lw   r4, 4(r2)
        beq  r4, r0, fu_no_pitch
        li   r7, 0x092C          # build R in TMP
        sw   r0, 0(r7)
        sw   r0, 4(r7)
        sw   r0, 8(r7)
        sw   r0, 12(r7)
        sw   r0, 16(r7)
        sw   r0, 20(r7)
        sw   r0, 24(r7)
        sw   r0, 28(r7)
        sw   r0, 32(r7)
        li   r8, 0x00010000
        sw   r8, 0(r7)           # [0][0] = 1
        li   r8, 0x0000FFE3      # cos(0.03)
        sw   r8, 16(r7)          # [1][1] = cos
        sw   r8, 32(r7)          # [2][2] = cos
        li   r8, 0x000007AE      # sin(0.03)
        slt  r9, r4, r0          # negative pitch -> negate sin
        beq  r9, r0, fu_p_pos
        sub  r8, r0, r8
fu_p_pos:
        sub  r9, r0, r8
        sw   r9, 20(r7)          # [1][2] = -sin
        sw   r8, 28(r7)          # [2][1] = +sin
        call mat_mul_rot
fu_no_pitch:

        # ---- roll: rotation about Z ----------------------------------------
        lw   r4, 8(r2)
        beq  r4, r0, fu_no_roll
        li   r7, 0x092C
        sw   r0, 0(r7)
        sw   r0, 4(r7)
        sw   r0, 8(r7)
        sw   r0, 12(r7)
        sw   r0, 16(r7)
        sw   r0, 20(r7)
        sw   r0, 24(r7)
        sw   r0, 28(r7)
        sw   r0, 32(r7)
        li   r8, 0x00010000
        sw   r8, 32(r7)          # [2][2] = 1
        li   r8, 0x0000FFE3      # cos(0.03)
        sw   r8, 0(r7)           # [0][0] = cos
        sw   r8, 16(r7)          # [1][1] = cos
        li   r8, 0x000007AE      # sin(0.03)
        slt  r9, r4, r0
        beq  r9, r0, fu_r_pos
        sub  r8, r0, r8
fu_r_pos:
        sub  r9, r0, r8
        sw   r9, 4(r7)           # [0][1] = -sin
        sw   r8, 12(r7)          # [1][0] = +sin
        call mat_mul_rot
fu_no_roll:

        # ---- thrust ---------------------------------------------------------
        li   r7, 0x0900
        lw   r8, 36(r7)          # SPEED
        lw   r4, 12(r2)
        li   r9, 762             # ACCEL, Q16.16 (0.0116 units/frame^2)
        mul  r9, r4, r9
        add  r8, r8, r9
        slt  r9, r8, r0          # clamp to 0
        beq  r9, r0, fu_sp_hi
        li   r8, 0
fu_sp_hi:
        li   r9, 0x00008000      # MAX_SPEED, Q16.16 = 0.5 units/frame
        slt  r10, r9, r8
        beq  r10, r0, fu_sp_ok
        mv   r8, r9
fu_sp_ok:
        sw   r8, 36(r7)

        # ---- renormalise every 16 frames -----------------------------------
        lw   r8, 40(r7)
        addi r8, r8, 1
        sw   r8, 40(r7)
        andi r8, r8, 0x0F
        bne  r8, r0, fu_done
        call reorthonormalise
fu_done:
        lw   r1, 0(r2)
        addi r2, r2, 16
        ret

# ===========================================================================
# to_view -- transform the world-space point at r4 into view space at r5.
#
#     view[i] = sum over k of ORIENT[i][k] * world[k]
#
# Every ship vertex goes through this before projection, so it is on the
# hottest path in the game. Multiply inlined; the accumulator lives in r11
# for the whole inner loop.
# ===========================================================================
to_view:
        mv   r8, r4              # world ptr
        mv   r9, r5              # view ptr
        li   r10, 0              # i
tv_i:
        li   r12, 3
        slt  r12, r10, r12
        beq  r12, r0, tv_done
        li   r11, 0              # accumulator, in a register
        li   r14, 0              # k
tv_k:
        li   r12, 3
        slt  r12, r14, r12
        beq  r12, r0, tv_store
        slli r12, r10, 1         # ORIENT[i][k]
        add  r12, r12, r10
        add  r12, r12, r14
        slli r12, r12, 2
        li   r13, 0x0900
        add  r12, r13, r12
        lw   r4, 0(r12)
        slli r12, r14, 2         # world[k]
        add  r12, r8, r12
        lw   r5, 0(r12)

        mul  r6, r4, r5
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6

        add  r11, r11, r4
        addi r14, r14, 1
        j    tv_k
tv_store:
        slli r12, r10, 2
        add  r12, r9, r12
        sw   r11, 0(r12)
        addi r10, r10, 1
        j    tv_i
tv_done:
        ret

# ===========================================================================
# advance_world -- move every active object past the stationary player.
#
# The player never moves; the world moves. Forward is ROW 2 of the
# orientation matrix, and speed is Q16.16, so the displacement per axis is a
# plain fixed-point multiply:
#
#     obj[k] -= q_mul(forward[k], speed)
#
# SPEED HAD TO BECOME Q16.16 FOR THIS TO WORK. It was originally a plain
# integer 0..40, which made the displacement 40 Q16.16 units per frame --
# 0.0006 world units, or twelve minutes to cross twenty units. On hardware
# that read as "thrust does nothing at all".
#
# Multiply inlined, so the object pointer stays in a register and nothing
# spills.
#
#   r8   object pointer      r9  object index
#   r10  axis index          r11 forward[k] / product
#   r4, r5 multiply operands; r6, r7 multiply scratch
#   r12..r15 addresses
# ===========================================================================
advance_world:
        li   r14, 0x0900
        lw   r15, 36(r14)        # SPEED, Q16.16
        beq  r15, r0, aw_done    # stationary: nothing to do

        li   r9, 0               # object index
aw_obj:
        li   r12, 16
        slt  r12, r9, r12
        beq  r12, r0, aw_done

        slli r12, r9, 5          # 32 bytes per object
        li   r13, 0x0A00
        add  r8, r13, r12

        lw   r12, 16(r8)         # active flag
        beq  r12, r0, aw_next

        li   r10, 0              # axis
aw_axis:
        li   r12, 3
        slt  r12, r10, r12
        beq  r12, r0, aw_next

        slli r12, r10, 2
        li   r13, 0x0918         # ORIENT row 2 = forward
        add  r13, r13, r12
        lw   r4, 0(r13)          # forward[k]
        mv   r5, r15             # speed

        mul  r6, r4, r5          # --- inline q_mul ---
        mulh r7, r4, r5
        srli r6, r6, 16
        slli r7, r7, 16
        or   r4, r7, r6

        add  r13, r8, r12
        lw   r11, 0(r13)
        sub  r11, r11, r4        # the world moves TOWARD the player
        sw   r11, 0(r13)

        addi r10, r10, 1
        j    aw_axis
aw_next:
        addi r9, r9, 1
        j    aw_obj
aw_done:
        ret


# ===========================================================================
# ==== viewport.s ========================================================
# ===========================================================================

# viewport.s -- world objects to GPU display list
#
# Turns the object table into line segments on the main panel. This is the
# piece that makes the flight model visible.
#
# ============================== THE PIPELINE ================================
#
#   for each object:
#       view_pos = to_view(world_pos)        apply player rotation
#       reject if behind the near plane or beyond the far plane
#       for each model vertex:
#           v = to_view(vertex) + view_pos   ships are world-oriented in v1
#           project to screen
#       for each edge:
#           skip if either endpoint was rejected
#           emit CMD_LINE
#
# ================================ PROJECTION ================================
#
# PERSPECTIVE, unlike every previous demo -- d5/d6/d8 were all orthographic,
# which is fine for a spinning object but wrong for a space game where
# distance has to read as size.
#
#     px = CX + (x * FOCAL) / z
#     py = CY - (y * FOCAL) / z        y NEGATED: screen y grows downward
#
# x and z are both Q16.16, so the fixed-point scale CANCELS in the divide and
# the result is pixels directly -- no shift needed. FOCAL 110 gives about a
# 60 degree horizontal field of view on a 128-wide panel.
#
# One `div` per axis per vertex, 36 cycles. At 6 ships x 20 vertices that is
# 8,640 cycles, 1.4% of a frame, so no reciprocal table is needed and the code
# stays simple. Verified: x*FOCAL peaks around 216M against int32's 2.1B, so
# there is 9x headroom.
#
# ================================= CLIPPING =================================
#
# Only NEAR-plane rejection is done. A vertex behind the eye projects to a
# MIRRORED position on the opposite side of the screen -- visually
# catastrophic, and not fixable by clamping.
#
# Vertices merely off the sides are left to the GPU: line_raster already
# bounds-checks every fragment against the framebuffer, so an off-screen
# endpoint wastes a few cycles and draws nothing wrong. Proper edge clipping
# would cost several hundred bytes to save cycles we have in abundance.
#
# ------------------------------------------------------------------- MEMORY
#   0x0900  ORIENT      player orientation (from flight.s)
#   0x0A00  OBJECTS     16 x 8 words:
#                         0..2  world position x,y,z  Q16.16, relative to player
#                         3     model index
#                         4     active flag (0 = slot unused)
#   0x0C00  PROJ        32 x 2 words: screen x,y per vertex
#                         a y of -32768 marks a REJECTED vertex
#   0x0C80  VSCRATCH    view-space working vectors
#   0x0D00  MODELS      model table, see the format below
#
#   MODEL FORMAT (word-aligned, from the data image):
#     word 0    vertex count
#     word 1    edge count
#     words 2.. vertices, 3 words each, Q16.16 model space
#     then      edges, one word each, packed (b << 8) | a
#
# ---------------------------------------------------------------- REGISTERS
#   r1 link, r2 stack
#   r8, r9, r10, r11  loop counters and pointers -- never touched by q_mul
#   r4, r5            multiply/divide operands
#   r6, r7            multiply scratch
#   r12..r15          addresses and temporaries

# ===========================================================================
# project -- view-space point at r4 -> screen pair at r5.
#
# Writes py = -32768 to mark a rejected vertex. Using a sentinel rather than a
# separate valid-flag array keeps the per-vertex record at exactly two words,
# so PROJ indexes with a single shift.
# ===========================================================================
project:
        lw   r12, 8(r4)          # z
        li   r13, 0x00008000     # NEAR = 0.5
        slt  r14, r12, r13
        bne  r14, r0, pr_reject
        li   r13, 0x0FA00000     # FAR = 4000.0
        slt  r14, r13, r12
        bne  r14, r0, pr_reject

        lw   r15, 0(r4)          # x
        li   r13, 110            # FOCAL
        mul  r15, r15, r13
        div  r15, r15, r12       # (x * FOCAL) / z  -- Q16 cancels, gives px
        addi r15, r15, 64        # + CX
        sw   r15, 0(r5)

        lw   r15, 4(r4)          # y
        li   r13, 110
        mul  r15, r15, r13
        div  r15, r15, r12
        li   r13, 32             # CY - (y*FOCAL)/z : screen y grows DOWNWARD
        sub  r15, r13, r15
        sw   r15, 4(r5)
        ret
pr_reject:
        li   r15, -32768         # sentinel: this vertex is unusable
        sw   r15, 4(r5)
        ret

# ===========================================================================
# render_objects -- walk the object table and emit the whole display list.
#
# Assumes the caller has already selected the viewport panel and cleared it.
# Leaves the command cursor in r12 and the primitive count in r13 so the
# caller can terminate and fire the doorbell.
# ===========================================================================
render_objects:
        addi r2, r2, -4
        sw   r1, 0(r2)

        # r3 is the SCRATCH BASE for this routine's spill slots.
        #
        # Store/load immediates are 12-bit SIGNED (max 2047), and the
        # assembler TRUNCATES an out-of-range offset SILENTLY -- `sw r4,
        # 3264(r0)` encodes as -832 with no error at all. Every spill slot
        # here lives above 0x0CC0 = 3264, so absolute addressing from r0 would
        # have written to garbage. Holding the base in a register keeps every
        # offset small and in range.
        li   r3, 0x0CC0

        # The command cursor and primitive count live in SPILL SLOTS, not
        # registers, because the emit path is reached through two nested loops
        # and several calls. They must be INITIALISED here -- setting only the
        # registers left the slots holding whatever was in memory, and the
        # first render emitted zero primitives.
        li   r12, 0x3000
        sw   r12, 32(r3)         # command cursor
        sw   r0,  36(r3)         # primitive count
        li   r8, 0               # object index

ro_obj:
        li   r14, 16
        slt  r14, r8, r14
        beq  r14, r0, ro_end

        slli r14, r8, 5          # object stride = 8 words = 32 bytes
        li   r15, 0x0A00
        add  r9, r15, r14        # r9 = this object

        lw   r14, 16(r9)         # active flag
        beq  r14, r0, ro_next

        # ---- object position into view space ------------------------------
        mv   r4, r9
        li   r5, 0x0C80          # VSCRATCH: object view position
        sw   r8, 0(r3)      # park the object index across the calls
        sw   r9, 4(r3)
        call to_view
        lw   r8, 0(r3)
        lw   r9, 4(r3)

        # ---- reject the whole object if out of range ----------------------
        li   r14, 0x0C80
        lw   r15, 8(r14)         # view z
        li   r13, 0x00008000
        slt  r13, r15, r13
        bne  r13, r0, ro_next_restore
        li   r13, 0x0FA00000
        slt  r13, r13, r15
        bne  r13, r0, ro_next_restore

        # ---- locate this object's model -----------------------------------
        lw   r14, 12(r9)         # model index
        slli r14, r14, 7         # 128 bytes per model slot
        li   r15, 0x0D00
        add  r10, r15, r14       # r10 = model base
        sw   r10, 8(r3)

        # ---- project every vertex -----------------------------------------
        lw   r11, 0(r10)         # vertex count
        sw   r11, 12(r3)
        li   r14, 0
        sw   r14, 16(r3)     # vertex index
rv_loop:
        lw   r14, 16(r3)
        lw   r11, 12(r3)
        slt  r15, r14, r11
        beq  r15, r0, rv_done

        # vertex address = model + 8 + i*12
        slli r15, r14, 2
        slli r13, r14, 3
        add  r15, r15, r13       # i*12
        lw   r10, 8(r3)
        add  r15, r10, r15
        addi r4, r15, 8
        li   r5, 0x0C90          # VSCRATCH: rotated vertex
        call to_view

        # add the object's view position -- this is what places the ship
        li   r14, 0x0C90
        li   r15, 0x0C80
        lw   r4, 0(r14)
        lw   r5, 0(r15)
        add  r4, r4, r5
        sw   r4, 0(r14)
        lw   r4, 4(r14)
        lw   r5, 4(r15)
        add  r4, r4, r5
        sw   r4, 4(r14)
        lw   r4, 8(r14)
        lw   r5, 8(r15)
        add  r4, r4, r5
        sw   r4, 8(r14)

        lw   r14, 16(r3)
        slli r5, r14, 3          # PROJ entry = 2 words
        li   r15, 0x0C00
        add  r5, r15, r5
        li   r4, 0x0C90
        call project

        lw   r14, 16(r3)
        addi r14, r14, 1
        sw   r14, 16(r3)
        j    rv_loop
rv_done:

        # ---- emit the edges ------------------------------------------------
        lw   r10, 8(r3)
        lw   r11, 0(r10)         # vertex count
        lw   r14, 4(r10)         # edge count
        sw   r14, 20(r3)
        # edges start after the vertices: model + 8 + nverts*12
        slli r15, r11, 2
        slli r13, r11, 3
        add  r15, r15, r13
        add  r15, r10, r15
        addi r15, r15, 8
        sw   r15, 24(r3)

        li   r14, 0
        sw   r14, 28(r3)     # edge index
re_loop:
        lw   r14, 28(r3)
        lw   r15, 20(r3)
        slt  r13, r14, r15
        beq  r13, r0, re_done

        slli r15, r14, 2
        lw   r13, 24(r3)
        add  r15, r13, r15
        lw   r15, 0(r15)         # packed edge (b<<8)|a
        andi r10, r15, 0xFF      # a
        srli r11, r15, 8
        andi r11, r11, 0xFF      # b

        slli r10, r10, 3
        li   r15, 0x0C00
        add  r10, r15, r10       # PROJ[a]
        slli r11, r11, 3
        add  r11, r15, r11       # PROJ[b]

        # skip the edge if either endpoint was rejected
        li   r15, -32768
        lw   r13, 4(r10)
        beq  r13, r15, re_next
        lw   r13, 4(r11)
        beq  r13, r15, re_next

        # ---- emit CMD_LINE -------------------------------------------------
        lw   r13, 32(r3)     # command cursor
        li   r15, 1              # CMD_LINE
        sw   r15, 0(r13)
        addi r13, r13, 4

        lw   r4, 0(r10)          # a.x
        lw   r5, 4(r10)          # a.y
        andi r4, r4, 0xFFF       # the GPU packs 12 bits per axis; masking
        andi r5, r5, 0xFFF       # here means an off-screen endpoint wraps
        slli r5, r5, 12          # rather than corrupting the opcode field
        add  r4, r4, r5
        sw   r4, 0(r13)
        addi r13, r13, 4

        lw   r4, 0(r11)
        lw   r5, 4(r11)
        andi r4, r4, 0xFFF
        andi r5, r5, 0xFFF
        slli r5, r5, 12
        add  r4, r4, r5
        sw   r4, 0(r13)
        addi r13, r13, 4
        sw   r13, 32(r3)

        lw   r13, 36(r3)     # primitive count
        addi r13, r13, 1
        sw   r13, 36(r3)

re_next:
        lw   r14, 28(r3)
        addi r14, r14, 1
        sw   r14, 28(r3)
        j    re_loop
re_done:

ro_next_restore:
        lw   r8, 0(r3)
        lw   r9, 4(r3)
ro_next:
        addi r8, r8, 1
        j    ro_obj
ro_end:
        lw   r12, 32(r3)
        lw   r13, 36(r3)
        lw   r1, 0(r2)
        addi r2, r2, 4
        ret


# ===========================================================================
# ==== hud.s =============================================================
# ===========================================================================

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
