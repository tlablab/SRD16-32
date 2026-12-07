# d4_ball.s -- demo 4: bouncing ball with switch-set physics
#
# The point of this demo is to make FIXED-POINT arithmetic visible and
# tangible. Get the scaling wrong and the ball visibly teleports or crawls,
# which teaches the concept far better than a number in a log.
#
# ---------------------------------------------------------------- CONTROLS
#   B[1:0]  gravity:    00 = 2   01 = 4   10 = 8   11 = 16   (8.8 units/frame)
#   B[3:2]  elasticity: 00 = 100%  01 = 75%  10 = 50%  11 = 25%
#   B[4]    launch: reset the ball to the top-left with a sideways kick
#   B[5]    freeze
#   B[6]    trail: do NOT clear, so the ball paints its path
#   B[7]    (unused)
#
# LEDs: bit0 frozen, bit1 trail mode, bits[3:2] gravity setting
#
# ===================== WHY 8.8 FIXED POINT =================================
#
# Position and velocity need sub-pixel precision. With integer pixels the
# ball moves in whole-pixel jumps and gravity cannot be tuned finely -- the
# slowest non-zero fall is 1 px/frame, which at 43 fps is already fast.
#
# 8.8 means the low 8 bits are the fraction:
#
#     256 = 1.0000 px        128 = 0.5000 px
#      26 = 0.1016 px          1 = 0.0039 px
#
# Screen coordinates become 0..0x7F00 (x) and 0..0x3F00 (y) -- far inside
# 32-bit signed, so there is no overflow risk anywhere in this program.
#
# Rendering is one arithmetic shift:  srai r_px, r_x, 8
# ARITHMETIC, not logical, so a negative intermediate still clamps correctly.
#
# ================== EVERYTHING IS SHIFTS AND ADDS ==========================
#
# No multiply appears in this program. The SRD-16's multiplier takes ~32
# cycles and blocks the pipeline, so physics that needs a multiply per frame
# per axis would be wasteful. Instead:
#
#   gravity     vy += g                     one add
#   elasticity  v = v - (v >> n)            one shift, one subtract
#                 n=2 -> 75%   n=1 -> 50%   n=2 twice -> ~56%
#
# That is the real lesson: choosing a representation that makes the common
# operation cheap matters more than raw arithmetic throughput.
#
# ==================== THE BOUNCE JITTER TRAP ===============================
#
# The naive bounce is `if y > floor: vy = -vy`. It looks right and is wrong.
#
# As energy drains, vy shrinks until the ball sinks slightly past the floor
# each frame and flips sign without ever recovering -- it vibrates on the
# floor line forever instead of coming to rest. Simulated over 200 frames it
# never settles.
#
# Two things fix it, and both are needed:
#   1. CLAMP the position back to the boundary, so the overshoot does not
#      accumulate
#   2. ZERO tiny velocities, so the ball actually stops
#
# ---------------------------------------------------------------- REGISTERS
#   r1 link, r2 stack -- untouched (no subroutines in this program)
#
#   r3  command RAM 0x3000     r8  GPU CTRL 0x2140
#   r9  port A 0x2000          r10 port B 0x2010
#   r4  x  (8.8)               r5  y  (8.8)
#   r6  vx (8.8)               r7  vy (8.8)
#   r11 input byte             r12 command cursor
#   r13, r15 scratch
#
# Deliberately flat: no calls means no register-lifetime hazards, which is
# what caused the trouble in d2 and d3.
#
# ------------------------------------------------------------------ LIMITS
# Boundaries are inset by 2 px so the ball never straddles the screen edge.
#   LO = 2*256 = 512    HIX = 125*256 = 32000    HIY = 61*256 = 15616

        li   r3,  0x3000
        li   r8,  0x2140
        li   r9,  0x2000
        li   r10, 0x2010

        li   r15, 0x3F
        sw   r15, 0(r9)          # DDRA: LEDs are outputs
        sw   r0,  0(r10)         # DDRB: all inputs

        # initial state: near the top-left, moving right
        li   r4, 5120            # x  = 20.0 px
        li   r5, 2048            # y  =  8.0 px
        li   r6, 180             # vx = 0.70 px/frame
        li   r7, 0               # vy = 0

# ===========================================================================
frame:
        lw   r11, 8(r10)         # PINB
        andi r11, r11, 0xFF

        # ---- B[4]: launch (reset with a kick) ------------------------------
        andi r15, r11, 0x10
        beq  r15, r0, no_launch
        li   r4, 5120
        li   r5, 2048
        li   r6, 180
        li   r7, 0
no_launch:

        # ---- B[5]: freeze --------------------------------------------------
        andi r15, r11, 0x20
        bne  r15, r0, skip_physics

        # ---- gravity: vy += g, selected by B[1:0] --------------------------
        andi r15, r11, 0x03
        beq  r15, r0, g_is_2
        li   r13, 1
        beq  r15, r13, g_is_4
        li   r13, 2
        beq  r15, r13, g_is_8
        li   r13, 16
        j    g_have
g_is_2:
        li   r13, 2
        j    g_have
g_is_4:
        li   r13, 4
        j    g_have
g_is_8:
        li   r13, 8
g_have:
        add  r7, r7, r13

        # ---- integrate: position += velocity -------------------------------
        add  r4, r4, r6
        add  r5, r5, r7

        # ---- left wall ------------------------------------------------------
        li   r13, 512            # LO
        slt  r15, r4, r13
        beq  r15, r0, chk_right
        mv   r4, r13             # clamp -- see the jitter note in the header
        sub  r6, r0, r6          # reverse
        j    apply_elas_x
chk_right:
        li   r13, 32000          # HIX
        slt  r15, r13, r4
        beq  r15, r0, chk_top
        mv   r4, r13
        sub  r6, r0, r6
        j    apply_elas_x

apply_elas_x:
        # elasticity on vx: v = v - (v >> n), n from B[3:2]
        andi r15, r11, 0x0C
        beq  r15, r0, ex_done    # 00 = 100%, keep all the speed
        li   r13, 4
        beq  r15, r13, ex_75
        li   r13, 8
        beq  r15, r13, ex_50
        srai r13, r6, 2          # 25%: v>>2
        mv   r6, r13
        j    ex_done
ex_75:
        srai r13, r6, 2
        sub  r6, r6, r13
        j    ex_done
ex_50:
        srai r6, r6, 1
ex_done:

chk_top:
        li   r13, 512            # LO
        slt  r15, r5, r13
        beq  r15, r0, chk_floor
        mv   r5, r13
        sub  r7, r0, r7
        j    apply_elas_y

chk_floor:
        li   r13, 15616          # HIY
        slt  r15, r13, r5
        beq  r15, r0, phys_done
        mv   r5, r13             # CLAMP, so overshoot cannot accumulate
        sub  r7, r0, r7

apply_elas_y:
        andi r15, r11, 0x0C
        beq  r15, r0, ey_done
        li   r13, 4
        beq  r15, r13, ey_75
        li   r13, 8
        beq  r15, r13, ey_50
        srai r13, r7, 2
        mv   r7, r13
        j    ey_done
ey_75:
        srai r13, r7, 2
        sub  r7, r7, r13
        j    ey_done
ey_50:
        srai r7, r7, 1
ey_done:
        # ---- kill tiny velocities so the ball comes to REST ----------------
        # Without this it vibrates on the floor line forever: vy shrinks but
        # never reaches zero, so it sinks a fraction and flips sign every
        # frame. Threshold 64 = 0.25 px/frame.
        li   r13, 64
        slt  r15, r7, r13        # vy < 64 ?
        beq  r15, r0, phys_done
        li   r13, -64
        slt  r15, r7, r13        # vy < -64 ?
        bne  r15, r0, phys_done
        li   r7, 0               # -64 <= vy < 64 : stop

phys_done:
skip_physics:

        # ---- clear, unless B[6] selects trail mode -------------------------
        andi r15, r11, 0x40
        bne  r15, r0, no_clear
        li   r15, 2
        sw   r15, 0(r8)          # CTRL = clear
wait_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2
        bne  r15, r0, wait_clr
no_clear:

        # ---- build the display list -----------------------------------------
        # r4/r5 hold the 8.8 positions and must NOT be used as scratch here.
        # An earlier draft did exactly that and then tried to reload them from
        # memory that was never written -- the same register-lifetime mistake
        # that cost time in d2 and d3. Scratch here is r11/r13/r14/r15 only:
        # r13 = px, r14 = py, r15 = packed vertex, r11 = temp x.
        mv   r12, r3

        sw   r11, 0(r0)          # stash the input byte; r11 becomes scratch
        srai r13, r4, 8          # px
        srai r14, r5, 8          # py

        # A 3x3 block, drawn as three horizontal lines so it is clearly
        # visible against the border.
        li   r1, 1               # CMD_LINE (r1 is free: this program has no calls)

        # --- row py-1 ---
        sw   r1, 0(r12)
        addi r12, r12, 4
        addi r15, r14, -1
        slli r15, r15, 12
        addi r11, r13, -1
        add  r15, r15, r11
        sw   r15, 0(r12)
        addi r12, r12, 4
        addi r15, r14, -1
        slli r15, r15, 12
        addi r11, r13, 1
        add  r15, r15, r11
        sw   r15, 0(r12)
        addi r12, r12, 4

        # --- row py ---
        sw   r1, 0(r12)
        addi r12, r12, 4
        slli r15, r14, 12
        addi r11, r13, -1
        add  r15, r15, r11
        sw   r15, 0(r12)
        addi r12, r12, 4
        slli r15, r14, 12
        addi r11, r13, 1
        add  r15, r15, r11
        sw   r15, 0(r12)
        addi r12, r12, 4

        # --- row py+1 ---
        sw   r1, 0(r12)
        addi r12, r12, 4
        addi r15, r14, 1
        slli r15, r15, 12
        addi r11, r13, -1
        add  r15, r15, r11
        sw   r15, 0(r12)
        addi r12, r12, 4
        addi r15, r14, 1
        slli r15, r15, 12
        addi r11, r13, 1
        add  r15, r15, r11
        sw   r15, 0(r12)
        addi r12, r12, 4

        # ---- border, so the bounce boundaries are visible -------------------
        sw   r1, 0(r12)
        addi r12, r12, 4
        sw   r0, 0(r12)
        addi r12, r12, 4
        li   r15, 127
        sw   r15, 0(r12)
        addi r12, r12, 4

        sw   r1, 0(r12)
        addi r12, r12, 4
        li   r15, 0x3F000
        sw   r15, 0(r12)
        addi r12, r12, 4
        li   r15, 0x3F07F
        sw   r15, 0(r12)
        addi r12, r12, 4

        sw   r1, 0(r12)
        addi r12, r12, 4
        sw   r0, 0(r12)
        addi r12, r12, 4
        li   r15, 0x3F000
        sw   r15, 0(r12)
        addi r12, r12, 4

        sw   r1, 0(r12)
        addi r12, r12, 4
        li   r15, 127
        sw   r15, 0(r12)
        addi r12, r12, 4
        li   r15, 0x3F07F
        sw   r15, 0(r12)
        addi r12, r12, 4

        sw   r0, 0(r12)          # CMD_NOP

        # ---- render -----------------------------------------------------------
        li   r15, 1
        sw   r15, 0(r8)          # CTRL = run

        # ---- vsync -------------------------------------------------------------
        # Sample FRAMES BEFORE waiting, not after rendering, so an overrun
        # cannot make the wait return immediately and start the next frame
        # mid-scan.
        lw   r15, 8(r8)
wait_vs:
        lw   r13, 8(r8)
        beq  r13, r15, wait_vs

        # ---- LEDs ---------------------------------------------------------------
        lw   r11, 0(r0)          # restore the input byte
        li   r15, 0
        andi r13, r11, 0x20
        beq  r13, r0, led_nf
        ori  r15, r15, 0x01
led_nf:
        andi r13, r11, 0x40
        beq  r13, r0, led_nt
        ori  r15, r15, 0x02
led_nt:
        andi r13, r11, 0x03
        slli r13, r13, 2
        or   r15, r15, r13
        sw   r15, 4(r9)

        j    frame