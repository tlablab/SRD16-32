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
