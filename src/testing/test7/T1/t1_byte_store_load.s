# t1_byte_store_load.s -- byte store/load, every lane, both extensions
#
# Halt code 0 = all passed. Any other value = the ID of the first failing
# check (each check has a unique ID, so the code tells you exactly what broke).
#
# Covers the thing most likely to be wrong in a sub-word implementation:
#   * a byte store must modify ONLY its own lane, leaving the other 3 intact
#   * the byte lane is chosen by addr[1:0]
#   * lb sign-extends, lbu zero-extends
#   * extension happens AFTER lane selection (a naive implementation that
#     extends bit 7 of the whole word gets lanes 1-3 wrong)

        li   r14, 0x100          # scratch word address (word-aligned)
        li   r15, 0x1ffc         # halt address

        # ---- seed a known word: 0x00000000 -------------------------------
        sw   r0, 0(r14)

        # ---- store 0xAA into each lane in turn, check placement ----------
        li   r5, 0xAA

        sb   r5, 0(r14)          # lane 0
        lw   r6, 0(r14)
        li   r7, 0x000000AA
        li   r3, 1               # check ID 1
        bne  r6, r7, fail

        sw   r0, 0(r14)          # clear
        sb   r5, 1(r14)          # lane 1
        lw   r6, 0(r14)
        li   r7, 0x0000AA00
        li   r3, 2
        bne  r6, r7, fail

        sw   r0, 0(r14)
        sb   r5, 2(r14)          # lane 2
        lw   r6, 0(r14)
        li   r7, 0x00AA0000
        li   r3, 3
        bne  r6, r7, fail

        sw   r0, 0(r14)
        sb   r5, 3(r14)          # lane 3
        lw   r6, 0(r14)
        li   r7, 0xAA000000
        li   r3, 4
        bne  r6, r7, fail

        # ---- a byte store must not disturb the other lanes ---------------
        li   r5, 0xFFFFFFFF
        sw   r5, 0(r14)          # word = all ones
        li   r5, 0x00
        sb   r5, 2(r14)          # zero ONLY lane 2
        lw   r6, 0(r14)
        li   r7, 0xFF00FFFF
        li   r3, 5
        bne  r6, r7, fail

        # ---- lbu zero-extends, every lane --------------------------------
        li   r5, 0x81726354
        sw   r5, 0(r14)

        lbu  r6, 0(r14)
        li   r7, 0x54
        li   r3, 6
        bne  r6, r7, fail

        lbu  r6, 1(r14)
        li   r7, 0x63
        li   r3, 7
        bne  r6, r7, fail

        lbu  r6, 2(r14)
        li   r7, 0x72
        li   r3, 8
        bne  r6, r7, fail

        lbu  r6, 3(r14)
        li   r7, 0x81
        li   r3, 9
        bne  r6, r7, fail

        # ---- lb sign-extends, based on the SELECTED lane's bit 7 ---------
        # lane 0 = 0x54 (positive), lane 3 = 0x81 (negative). A bug that
        # extends before selecting would get these the same way round.
        lb   r6, 0(r14)
        li   r7, 0x54
        li   r3, 10
        bne  r6, r7, fail

        lb   r6, 3(r14)
        li   r7, 0xFFFFFF81      # 0x81 sign-extended
        li   r3, 11
        bne  r6, r7, fail

        # lane 1 = 0x63 positive, lane 2 = 0x72 positive
        lb   r6, 1(r14)
        li   r7, 0x63
        li   r3, 12
        bne  r6, r7, fail

        lb   r6, 2(r14)
        li   r7, 0x72
        li   r3, 13
        bne  r6, r7, fail

        # ---- a negative byte in a middle lane ----------------------------
        li   r5, 0x0080FF00      # lane 1 = 0xFF, lane 2 = 0x80: both negative
        sw   r5, 0(r14)

        lb   r6, 1(r14)
        li   r7, 0xFFFFFFFF
        li   r3, 14
        bne  r6, r7, fail

        lb   r6, 2(r14)
        li   r7, 0xFFFFFF80
        li   r3, 15
        bne  r6, r7, fail

        lbu  r6, 2(r14)
        li   r7, 0x80
        li   r3, 16
        bne  r6, r7, fail

        # ---- all passed --------------------------------------------------
        sw   r0, 0(r15)          # halt code 0
        j    done

fail:
        sw   r3, 0(r15)          # halt code = failing check ID
done:
        j    done