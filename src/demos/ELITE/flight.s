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