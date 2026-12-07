# t4_word_regression.s -- word behaviour must be UNCHANGED by the extension
#
# Halt code 0 = pass, else the failing check ID.
#
# The byte/halfword change touched ctrl_t, instr_decoder, the LSU, dmem and
# the WB stage -- all on paths that ordinary word loads/stores use. Word
# encodings are funct3=000, deliberately identical to the pre-extension
# encoding, so every one of these must behave exactly as it always did.
# If this test fails, the extension broke existing code.

        li   r14, 0x200
        li   r15, 0x1ffc

        # ---- basic word round-trip ----------------------------------------
        li   r5, 0xDEADBEEF
        sw   r5, 0(r14)
        lw   r6, 0(r14)
        li   r3, 1
        bne  r6, r5, fail

        # ---- several words, positive and negative offsets ------------------
        li   r5, 0x11111111
        sw   r5, 0(r14)
        li   r5, 0x22222222
        sw   r5, 4(r14)
        li   r5, 0x33333333
        sw   r5, 8(r14)

        lw   r6, 0(r14)
        li   r7, 0x11111111
        li   r3, 2
        bne  r6, r7, fail

        lw   r6, 4(r14)
        li   r7, 0x22222222
        li   r3, 3
        bne  r6, r7, fail

        addi r8, r14, 8
        lw   r6, -4(r8)          # negative offset
        li   r7, 0x22222222
        li   r3, 4
        bne  r6, r7, fail

        # ---- word load-use hazard (distance 1) ------------------------------
        li   r5, 0x00000041
        sw   r5, 0(r14)
        lw   r6, 0(r14)
        addi r6, r6, 1
        li   r7, 0x42
        li   r3, 5
        bne  r6, r7, fail

        # ---- ALU ops still fine (adder_subtractor / DSP path) ---------------
        li   r5, 100
        li   r6, 37
        sub  r8, r5, r6
        li   r7, 63
        li   r3, 6
        bne  r8, r7, fail

        add  r8, r5, r6
        li   r7, 137
        li   r3, 7
        bne  r8, r7, fail

        # negative result
        sub  r8, r6, r5
        li   r7, -63
        li   r3, 8
        bne  r8, r7, fail

        # ---- shifts and logicals ---------------------------------------------
        li   r5, 0x0000FFFF
        slli r8, r5, 8
        li   r7, 0x00FFFF00
        li   r3, 9
        bne  r8, r7, fail

        li   r5, 0x80000000
        srai r8, r5, 4
        li   r7, 0xF8000000
        li   r3, 10
        bne  r8, r7, fail

        srli r8, r5, 4
        li   r7, 0x08000000
        li   r3, 11
        bne  r8, r7, fail

        # ---- multiply / divide (multi-cycle, stalls the pipe) ----------------
        li   r5, 1000
        li   r6, 7
        mul  r8, r5, r6
        li   r7, 7000
        li   r3, 12
        bne  r8, r7, fail

        div  r8, r5, r6          # 1000 / 7 = 142
        li   r7, 142
        li   r3, 13
        bne  r8, r7, fail

        rem  r8, r5, r6          # 1000 % 7 = 6
        li   r7, 6
        li   r3, 14
        bne  r8, r7, fail

        # a load immediately after a multi-cycle op
        li   r5, 0x5A5A5A5A
        sw   r5, 0(r14)
        mul  r8, r6, r6          # 49, stalls
        lw   r9, 0(r14)
        li   r3, 15
        bne  r9, r5, fail

        # ---- branches and jumps -----------------------------------------------
        li   r5, 5
        li   r6, 5
        li   r3, 16
        bne  r5, r6, fail        # must NOT be taken

        li   r6, 6
        beq  r5, r6, fail_beq    # must NOT be taken
        j    branch_ok
fail_beq:
        li   r3, 17
        j    fail
branch_ok:

        # ---- slt / sltu --------------------------------------------------------
        li   r5, -1
        li   r6, 1
        slt  r8, r5, r6          # signed: -1 < 1 -> 1
        li   r7, 1
        li   r3, 18
        bne  r8, r7, fail

        sltu r8, r5, r6          # unsigned: 0xFFFFFFFF < 1 -> 0
        li   r7, 0
        li   r3, 19
        bne  r8, r7, fail

        sw   r0, 0(r15)
        j    done
fail:
        sw   r3, 0(r15)
done:
        j    done