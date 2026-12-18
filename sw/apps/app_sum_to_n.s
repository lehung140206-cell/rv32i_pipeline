# MILESTONE 3 - SUM TO N (EASY, 1 point)
# RV32I only; no multiplication/division instructions or M extension.
# SW[9:0] : unsigned N (0..1023); S = 1 + 2 + ... + N (S=0 when N=0).
# KEY0 : latch N from SW; KEY2 : calculate; KEY3 : clear.
# KEY1 : unused. KEY register has pressed=1 (physical pins are active low).
# HEX0..HEX5 : decimal sum, least-significant digit at HEX0.
# HEX6..HEX7 : blank. Leading zeroes blanked; 0 is displayed as 0.
# LEDR : low 32 bits of sum; LEDG[0] : N latched; LEDG[2] : result valid.
# LEDB[0] : error (calculate before latching N); display 'Err'.
# Mechanical KEY debouncing belongs in board wrapper or software; this
# program uses edge detection, NOT a debounce filter.
# Assumes M3 memory map and HEX register active-high segment patterns.

.option norvc
.section .text
.globl _start

_start:
    lui  s0, 0x40002       # SW   base 0x4000_2000
    lui  s1, 0x40003       # KEY  base 0x4000_3000
    lui  s2, 0x40000       # LED  base 0x4000_0000
    lui  s3, 0x40001       # HEX  base 0x4000_1000
    addi s4, x0, 0        # previously sampled KEY state
    jal  ra, clear_all

main_loop:
    lw   t0, 0(s1)
    andi t0, t0, 15       # KEY[3:0]
    xor  t1, t0, s4       # bits that changed since last sample
    and  t1, t1, t0       # rising/press edges only
    addi s4, t0, 0
    andi t2, t1, 8        # KEY3: clear (highest priority)
    bne  t2, x0, key_clear
    andi t2, t1, 1        # KEY0: latch N
    bne  t2, x0, capture_n
    andi t2, t1, 4        # KEY2: sum
    bne  t2, x0, calculate
    jal  x0, main_loop

key_clear:
    jal  ra, clear_all
    jal  x0, main_loop

capture_n:
    lw   t0, 0(s0)
    andi s5, t0, 1023     # unsigned SW[9:0] (portable DE10/DE2)
    addi s6, x0, 1        # N valid=1; previous result invalidated
    addi s7, x0, 0
    sw   x0, 0(s2)        # LEDR: discard previous result
    sw   s6, 4(s2)        # LEDG: N captured
    sw   x0, 8(s2)        # LEDB: no error
    jal  ra, clear_hex
    jal  x0, main_loop

calculate:
    andi t0, s6, 1
    beq  t0, x0, calc_error  # KEY0 must latch N first
    addi t0, x0, 0        # running sum
    addi t1, s5, 0        # n down-counter
sum_loop:
    beq  t1, x0, sum_done
    add  t0, t0, t1       # S += n
    addi t1, t1, -1       # n -= 1
    jal  x0, sum_loop
sum_done:
    addi s7, t0, 0        # max 523776 for N=1023 (no overflow)
    ori  s6, s6, 4        # result-valid
    sw   s7, 0(s2)        # LEDR: sum
    sw   s6, 4(s2)        # LEDG: flags
    sw   x0, 8(s2)        # LEDB: clear error
    addi a0, s7, 0
    jal  ra, display_decimal
    jal  x0, main_loop

calc_error:
    sw   x0, 0(s2)
    addi t0, x0, 1
    sw   t0, 8(s2)        # LEDB[0]=1
    jal  ra, clear_hex
    addi t0, x0, 0x50     # 'r' (e,g segments)
    sw   t0, 0(s3)        # HEX0
    sw   t0, 4(s3)        # HEX1
    addi t0, x0, 0x79     # 'E'
    sw   t0, 8(s3)        # HEX2
    jal  x0, main_loop

# Clear outputs/state. Do not alter s4: KEY3 press shouldn't retrigger.
# The HEX clearing is INLINED so ra is not clobbered by another call.
clear_all:
    addi s5, x0, 0        # latched N
    addi s6, x0, 0        # flags
    addi s7, x0, 0        # result
    sw   x0, 0(s2)
    sw   x0, 4(s2)
    sw   x0, 8(s2)
    sw   x0, 0(s3)
    sw   x0, 4(s3)
    sw   x0, 8(s3)
    sw   x0, 12(s3)
    sw   x0, 16(s3)
    sw   x0, 20(s3)
    sw   x0, 24(s3)
    sw   x0, 28(s3)
    jalr x0, 0(ra)

clear_hex:
    sw   x0, 0(s3)
    sw   x0, 4(s3)
    sw   x0, 8(s3)
    sw   x0, 12(s3)
    sw   x0, 16(s3)
    sw   x0, 20(s3)
    sw   x0, 24(s3)
    sw   x0, 28(s3)
    jalr x0, 0(ra)

# Display unsigned decimal a0 in HEX5..HEX0, suppress leading zeros.
# Max number: 523776 (six digits). s8 saves caller's ra.
# t0 = remaining value; t1=place divisor; t4=HEX register offset.
display_decimal:
    addi s8, ra, 0
    addi t0, a0, 0
    addi t3, x0, 0        # nonzero leading digit seen?
    lui  t1, 0x18         # 0x18000 = 98304
    addi t1, t1, 1696     # 100000
    addi t4, x0, 20       # HEX5
    jal  ra, emit_place
    lui  t1, 0x2
    addi t1, t1, 1808     # 10000
    addi t4, x0, 16       # HEX4
    jal  ra, emit_place
    addi t1, x0, 1000
    addi t4, x0, 12       # HEX3
    jal  ra, emit_place
    addi t1, x0, 100
    addi t4, x0, 8        # HEX2
    jal  ra, emit_place
    addi t1, x0, 10
    addi t4, x0, 4        # HEX1
    jal  ra, emit_place
    addi t1, x0, 1
    addi t4, x0, 0        # HEX0 (ones always shown)
    jal  ra, emit_place
    jalr x0, 0(s8)

# Digit-by-digit division via repeated subtraction (RV32I only).
# s9 temporarily saves the caller return when calling encode_digit.
emit_place:
    addi t2, x0, 0        # digit=0
emit_loop:
    blt  t0, t1, emit_choose
    sub  t0, t0, t1
    addi t2, t2, 1
    jal  x0, emit_loop
emit_choose:
    beq  t4, x0, emit_digit  # always draw units
    bne  t3, x0, emit_digit
    beq  t2, x0, emit_blank
emit_digit:
    addi t3, x0, 1
    addi a1, t2, 0
    addi s9, ra, 0
    jal  ra, encode_digit
    add  t5, s3, t4
    sw   a0, 0(t5)
    jalr x0, 0(s9)
emit_blank:
    add  t5, s3, t4
    sw   x0, 0(t5)
    jalr x0, 0(ra)

# Input a1=0..9. Output a0=active-HIGH 7-seg register bitmap.
# bit 0..6 = a,b,c,d,e,f,g; M3 outputs ACTIVE-LOW board pins.
encode_digit:
    addi a0, x0, 0x3F     # digit 0
    beq  a1, x0, encode_ret
    addi t6, x0, 1
    beq  a1, t6, digit_1
    addi t6, x0, 2
    beq  a1, t6, digit_2
    addi t6, x0, 3
    beq  a1, t6, digit_3
    addi t6, x0, 4
    beq  a1, t6, digit_4
    addi t6, x0, 5
    beq  a1, t6, digit_5
    addi t6, x0, 6
    beq  a1, t6, digit_6
    addi t6, x0, 7
    beq  a1, t6, digit_7
    addi t6, x0, 8
    beq  a1, t6, digit_8
    addi a0, x0, 0x6F     # digit 9
    jal  x0, encode_ret
digit_1:
    addi a0, x0, 0x06
    jal  x0, encode_ret
digit_2:
    addi a0, x0, 0x5B
    jal  x0, encode_ret
digit_3:
    addi a0, x0, 0x4F
    jal  x0, encode_ret
digit_4:
    addi a0, x0, 0x66
    jal  x0, encode_ret
digit_5:
    addi a0, x0, 0x6D
    jal  x0, encode_ret
digit_6:
    addi a0, x0, 0x7D
    jal  x0, encode_ret
digit_7:
    addi a0, x0, 0x07
    jal  x0, encode_ret
digit_8:
    addi a0, x0, 0x7F
encode_ret:
    jalr x0, 0(ra)
