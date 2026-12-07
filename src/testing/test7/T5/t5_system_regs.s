# t5_system_regs.s -- MFSR / MTSR round-trip, no interrupts involved
#
# REQUIRES the assembler patch (assembler_system_patch.md).
# Halt code 0 = pass, else the failing check ID.
#
# Tests the system registers as plain readable/writable state. Deliberately
# does NOT enable interrupts -- this isolates the MFSR/MTSR datapath from the
# acceptance logic, so a failure here is unambiguously the register access.
#
# System register indices: 0 = EPC, 1 = CAUSE, 2 = STATUS

        li   r15, 0x1ffc

        # ---- STATUS starts at 0 (interrupts disabled out of reset) --------
        mfsr r5, 2
        li   r3, 1
        bne  r5, r0, fail

        # ---- write then read back STATUS ----------------------------------
        li   r6, 1
        mtsr 2, r6               # enable
        mfsr r5, 2
        li   r7, 1
        li   r3, 2
        bne  r5, r7, fail

        mtsr 2, r0               # disable again
        mfsr r5, 2
        li   r3, 3
        bne  r5, r0, fail

        # ---- EPC is a full 32-bit read/write register ----------------------
        li   r6, 0x12345678
        mtsr 0, r6
        mfsr r5, 0
        li   r3, 4
        bne  r5, r6, fail

        li   r6, 0xFFFFFFFF
        mtsr 0, r6
        mfsr r5, 0
        li   r3, 5
        bne  r5, r6, fail

        # ---- CAUSE likewise -------------------------------------------------
        li   r6, 0x0000000A
        mtsr 1, r6
        mfsr r5, 1
        li   r3, 6
        bne  r5, r6, fail

        # ---- the three registers are independent ----------------------------
        li   r6, 0xAAAAAAAA
        mtsr 0, r6               # EPC
        li   r6, 0x55555555
        mtsr 1, r6               # CAUSE
        li   r6, 1
        mtsr 2, r6               # STATUS

        mfsr r5, 0
        li   r7, 0xAAAAAAAA
        li   r3, 7
        bne  r5, r7, fail

        mfsr r5, 1
        li   r7, 0x55555555
        li   r3, 8
        bne  r5, r7, fail

        mfsr r5, 2
        li   r7, 1
        li   r3, 9
        bne  r5, r7, fail

        mtsr 2, r0               # leave interrupts disabled

        # ---- MFSR result feeds forwarding correctly -------------------------
        li   r6, 0x00000064      # 100
        mtsr 0, r6
        mfsr r5, 0
        addi r5, r5, 1           # consumed IMMEDIATELY after MFSR
        li   r7, 101
        li   r3, 10
        bne  r5, r7, fail

        # ---- MTSR's source value can come from a forwarded result -----------
        li   r6, 50
        addi r6, r6, 7           # r6 = 57, written the cycle before MTSR reads it
        mtsr 0, r6
        mfsr r5, 0
        li   r7, 57
        li   r3, 11
        bne  r5, r7, fail

        # ---- MTSR must NOT write a general register -------------------------
        # r4 is the field position MTSR's source occupies; it must be unchanged
        li   r4, 0x1234
        li   r6, 0x99
        mtsr 0, r6
        li   r7, 0x1234
        li   r3, 12
        bne  r4, r7, fail

        # ---- WFI with interrupts disabled and none pending ------------------
        # NOTE: skipped deliberately. WFI stalls until irq_req is asserted, so
        # with no interrupt source active it would hang forever. WFI is covered
        # in t6 where a timer can wake it.

        sw   r0, 0(r15)
        j    done
fail:
        sw   r3, 0(r15)
done:
        j    done