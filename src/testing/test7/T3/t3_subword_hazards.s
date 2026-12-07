# t3_subword_hazards.s -- sub-word loads through the forwarding network
#
# Halt code 0 = pass, else the failing check ID.
#
# The byte/halfword extension put a select-and-extend stage in WB, on the
# same path that feeds the load-use forwarding mux. This test specifically
# exercises a sub-word load whose result is consumed 1, 2 and 3 instructions
# later -- i.e. via the load-use stall, then via WB->EX forwarding, then from
# the settled register file. All three must agree.

        li   r14, 0x100
        li   r15, 0x1ffc

        li   r5, 0x807F0180
        sw   r5, 0(r14)

        # ---- distance 1: load-use hazard, needs a stall -------------------
        lb   r6, 0(r14)          # 0x80 -> 0xFFFFFF80
        addi r6, r6, 1           # consumed IMMEDIATELY
        li   r7, 0xFFFFFF81
        li   r3, 1
        bne  r6, r7, fail

        # ---- distance 2: WB -> EX forwarding ------------------------------
        lbu  r6, 0(r14)          # 0x80 zero-extended
        nop
        addi r6, r6, 1           # 0x81
        li   r7, 0x81
        li   r3, 2
        bne  r6, r7, fail

        # ---- distance 3: from the register file ---------------------------
        lb   r6, 1(r14)          # 0x01 -> 0x00000001
        nop
        nop
        addi r6, r6, 1
        li   r7, 2
        li   r3, 3
        bne  r6, r7, fail

        # ---- halfword at distance 1 ----------------------------------------
        lh   r6, 2(r14)          # 0x807F -> 0xFFFF807F
        addi r6, r6, 1
        li   r7, 0xFFFF8080
        li   r3, 4
        bne  r6, r7, fail

        lhu  r6, 2(r14)          # 0x807F zero-extended
        addi r6, r6, 1
        li   r7, 0x8080
        li   r3, 5
        bne  r6, r7, fail

        # ---- back-to-back sub-word loads to different registers ------------
        lb   r8,  0(r14)         # 0xFFFFFF80
        lbu  r9,  0(r14)         # 0x00000080
        lb   r10, 1(r14)         # 0x00000001
        add  r6, r8, r9          # 0xFFFFFF80 + 0x80 = 0x00000000
        li   r7, 0
        li   r3, 6
        bne  r6, r7, fail

        add  r6, r9, r10         # 0x80 + 1 = 0x81
        li   r7, 0x81
        li   r3, 7
        bne  r6, r7, fail

        # ---- store forwarding: value stored comes from a sub-word load -----
        lbu  r8, 3(r14)          # 0x80
        sb   r8, 4(r14)          # store it to the next word, lane 0
        lbu  r6, 4(r14)
        li   r7, 0x80
        li   r3, 8
        bne  r6, r7, fail

        # ---- a word load must still work identically after all this --------
        lw   r6, 0(r14)
        li   r7, 0x807F0180
        li   r3, 9
        bne  r6, r7, fail

        sw   r0, 0(r15)
        j    done
fail:
        sw   r3, 0(r15)
done:
        j    done