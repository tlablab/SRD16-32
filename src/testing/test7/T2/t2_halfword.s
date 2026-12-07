# t2_halfword.s -- halfword store/load, both offsets, both extensions
#
# Halt code 0 = pass, else the failing check ID.
#
# Halfword access uses addr[1] to pick which half, so only offsets 0 and 2
# are legal (offset 1 or 3 is misaligned = undefined, not tested here).

        li   r14, 0x100
        li   r15, 0x1ffc

        # ---- sh places into the correct half ------------------------------
        sw   r0, 0(r14)
        li   r5, 0xBEEF
        sh   r5, 0(r14)          # low half
        lw   r6, 0(r14)
        li   r7, 0x0000BEEF
        li   r3, 1
        bne  r6, r7, fail

        sw   r0, 0(r14)
        sh   r5, 2(r14)          # high half
        lw   r6, 0(r14)
        li   r7, 0xBEEF0000
        li   r3, 2
        bne  r6, r7, fail

        # ---- sh must not disturb the other half ---------------------------
        li   r5, 0xFFFFFFFF
        sw   r5, 0(r14)
        li   r5, 0x0000
        sh   r5, 0(r14)          # zero ONLY the low half
        lw   r6, 0(r14)
        li   r7, 0xFFFF0000
        li   r3, 3
        bne  r6, r7, fail

        li   r5, 0xFFFFFFFF
        sw   r5, 0(r14)
        li   r5, 0x0000
        sh   r5, 2(r14)          # zero ONLY the high half
        lw   r6, 0(r14)
        li   r7, 0x0000FFFF
        li   r3, 4
        bne  r6, r7, fail

        # ---- lhu zero-extends ---------------------------------------------
        li   r5, 0x87651234
        sw   r5, 0(r14)

        lhu  r6, 0(r14)
        li   r7, 0x1234
        li   r3, 5
        bne  r6, r7, fail

        lhu  r6, 2(r14)
        li   r7, 0x8765
        li   r3, 6
        bne  r6, r7, fail

        # ---- lh sign-extends on the SELECTED half's bit 15 -----------------
        # low half 0x1234 positive, high half 0x8765 negative
        lh   r6, 0(r14)
        li   r7, 0x1234
        li   r3, 7
        bne  r6, r7, fail

        lh   r6, 2(r14)
        li   r7, 0xFFFF8765
        li   r3, 8
        bne  r6, r7, fail

        # ---- the reverse polarity, to catch a swapped-half bug -------------
        li   r5, 0x1234FFFF      # low half negative, high half positive
        sw   r5, 0(r14)

        lh   r6, 0(r14)
        li   r7, 0xFFFFFFFF
        li   r3, 9
        bne  r6, r7, fail

        lh   r6, 2(r14)
        li   r7, 0x1234
        li   r3, 10
        bne  r6, r7, fail

        # ---- byte and halfword interacting on the same word ----------------
        sw   r0, 0(r14)
        li   r5, 0xAABB
        sh   r5, 0(r14)          # low half = 0xAABB
        li   r5, 0xCC
        sb   r5, 3(r14)          # lane 3 = 0xCC
        lw   r6, 0(r14)
        li   r7, 0xCC00AABB
        li   r3, 11
        bne  r6, r7, fail

        # word load still returns the whole thing unchanged
        lbu  r6, 0(r14)
        li   r7, 0xBB
        li   r3, 12
        bne  r6, r7, fail

        lbu  r6, 1(r14)
        li   r7, 0xAA
        li   r3, 13
        bne  r6, r7, fail

        sw   r0, 0(r15)
        j    done
fail:
        sw   r3, 0(r15)
done:
        j    done