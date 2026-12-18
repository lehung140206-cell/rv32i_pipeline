# MILESTONE 3 - FULL CALCULATOR (RV32I only)
# Input: SW[7:0] signed two's-complement operand (-128..127).
#        SW[9:8] operation: 00 ADD, 01 SUB, 10 MUL, 11 DIV.
# KEY0 capture A, KEY1 capture B, KEY2 calculate, KEY3 clear.
# KEY register is active-HIGH when pressed (board pins are active-LOW).
# Result on HEX0..HEX4 in DECIMAL; HEX5 = minus sign when negative.
# LEDR = low 32 result bits; LEDG bit0=A ready, bit1=B ready,
# LEDG bit2=result ready; LEDB bit0=error. Divide-by-zero displays Err.
# No hardware multiply/divide; no lookup reads from IMEM via LSU.
# Requires software/board debouncing as documented by TA.

.option norvc
.section .text
.globl _start

_start:
    lui  s0, 0x40002        # SW base       0x40002000
    lui  s1, 0x40003        # KEY base      0x40003000
    lui  s2, 0x40000        # LED base      0x40000000
    lui  s5, 0x40001        # HEX base      0x40001000
    addi s6, x0, 0          # previous KEY state
    jal  ra, clear_all

main_loop:
    lw   t0, 0(s1)          # KEY register: pressed=1
    andi t0, t0, 15         # only KEY[3:0]
    xor  t1, t0, s6         # bits that changed
    and  t1, t1, t0         # rising/press edges only
    addi s6, t0, 0          # preserve current state

    andi t2, t1, 8          # KEY3: reset (highest priority)
    bne  t2, x0, key_clear
    andi t2, t1, 1          # KEY0: capture A
    bne  t2, x0, capture_a
    andi t2, t1, 2          # KEY1: capture B
    bne  t2, x0, capture_b
    andi t2, t1, 4          # KEY2: calculate
    bne  t2, x0, calculate
    jal  x0, main_loop

key_clear:
    jal  ra, clear_all
    jal  x0, main_loop

capture_a:
    lw   t0, 0(s0)          # read SW
    slli t0, t0, 24
    srai s7, t0, 24         # sign extend SW[7:0] to 32-bit
    andi s9, s9, 3          # clear old result-ready flag
    ori  s9, s9, 1          # bit0: A captured
    sw   s9, 4(s2)          # LEDG = status
    sw   x0, 0(s2)          # remove previous output
    sw   x0, 8(s2)          # clear error LED
    jal  ra, clear_hex
    jal  x0, main_loop

capture_b:
    lw   t0, 0(s0)
    slli t0, t0, 24
    srai s8, t0, 24         # B = signed SW[7:0]
    andi s9, s9, 3
    ori  s9, s9, 2          # bit1: B captured
    sw   s9, 4(s2)
    sw   x0, 0(s2)
    sw   x0, 8(s2)
    jal  ra, clear_hex
    jal  x0, main_loop

calculate:
    andi t0, s9, 3
    addi t1, x0, 3
    bne  t0, t1, calc_error  # require both A and B
    lw   t0, 0(s0)          # operation from CURRENT SW[9:8]
    srli s10, t0, 8
    andi s10, s10, 3
    beq  s10, x0, calc_add
    addi t1, x0, 1
    beq  s10, t1, calc_sub
    addi t1, x0, 2
    beq  s10, t1, calc_mul
    jal  x0, calc_div

calc_add:
    add  a0, s7, s8
    jal  x0, result_ready

calc_sub:
    sub  a0, s7, s8
    jal  x0, result_ready

# Multiply using the low 32 bits of 2's-complement shift-and-add.
# Correct for signed 8-bit inputs because the product fits in int32.
calc_mul:
    addi t0, s7, 0          # shifted multiplicand
    addi t1, s8, 0          # multiplier bits (unsigned iteration)
    addi t2, x0, 0          # accumulator
mul_loop:
    beq  t1, x0, mul_done
    andi t3, t1, 1
    beq  t3, x0, mul_skip_add
    add  t2, t2, t0
mul_skip_add:
    slli t0, t0, 1
    srli t1, t1, 1
    jal  x0, mul_loop
mul_done:
    addi a0, t2, 0
    jal  x0, result_ready

# Signed integer division by repeated subtraction (truncate toward 0).
# Abs values are at most 128, so at most 128 subtraction iterations.
calc_div:
    beq  s8, x0, calc_error
    addi t0, s7, 0          # dividend
    addi t1, s8, 0          # divisor
    addi t2, x0, 0          # quotient sign: 0 positive / 1 negative
    blt  t0, x0, div_abs_a
    jal  x0, div_check_b
div_abs_a:
    sub  t0, x0, t0
    xori t2, t2, 1
div_check_b:
    blt  t1, x0, div_abs_b
    jal  x0, div_start
div_abs_b:
    sub  t1, x0, t1
    xori t2, t2, 1
div_start:
    addi t3, x0, 0          # nonnegative quotient
div_loop:
    blt  t0, t1, div_done
    sub  t0, t0, t1
    addi t3, t3, 1
    jal  x0, div_loop
div_done:
    addi a0, t3, 0
    beq  t2, x0, result_ready
    sub  a0, x0, a0
    jal  x0, result_ready

result_ready:
    addi s11, a0, 0         # saved signed result
    ori  s9, s9, 4          # mark result ready
    sw   s11, 0(s2)         # LEDR = result low bits
    sw   s9, 4(s2)          # LEDG status
    sw   x0, 8(s2)          # LEDB clear error
    jal  ra, display_decimal
    jal  x0, main_loop

calc_error:
    andi s9, s9, 3          # result is NOT ready
    sw   x0, 0(s2)
    sw   s9, 4(s2)
    addi t0, x0, 1
    sw   t0, 8(s2)          # LEDB[0] = error
    jal  ra, clear_hex
    addi t0, x0, 0x50       # 'r' = segments e,g
    sw   t0, 0(s5)          # HEX0 = r
    sw   t0, 4(s5)          # HEX1 = r
    addi t0, x0, 0x79       # 'E'
    sw   t0, 8(s5)          # HEX2 = E
    jal  x0, main_loop

# Clear status and displays. Preserve s6: KEY3 still pressed must not
# retrigger resets while held.
clear_all:
    addi s7, x0, 0          # A
    addi s8, x0, 0          # B
    addi s9, x0, 0          # flags
    addi s10, x0, 0         # selected operation
    addi s11, x0, 0         # result
    sw   x0, 0(s2)          # LEDR
    sw   x0, 4(s2)          # LEDG
    sw   x0, 8(s2)          # LEDB
    # clear_hex inlined to preserve the current return address (ra)
    sw   x0, 0(s5)
    sw   x0, 4(s5)
    sw   x0, 8(s5)
    sw   x0, 12(s5)
    sw   x0, 16(s5)
    sw   x0, 20(s5)
    sw   x0, 24(s5)
    sw   x0, 28(s5)
    jalr x0, 0(ra)

clear_hex:
    sw   x0, 0(s5)
    sw   x0, 4(s5)
    sw   x0, 8(s5)
    sw   x0, 12(s5)
    sw   x0, 16(s5)
    sw   x0, 20(s5)
    sw   x0, 24(s5)
    sw   x0, 28(s5)
    jalr x0, 0(ra)

# Print signed 32-bit result from a0 as at most five DECIMAL digits.
# This app's input bound gives a maximum magnitude of 16384.
# HEX0=units, HEX1=tens ... HEX4=ten-thousands, HEX5='-' or blank.
display_decimal:
    addi a7, ra, 0          # save caller return address
    addi t0, a0, 0          # work on absolute magnitude
    blt  t0, x0, display_negative
    sw   x0, 20(s5)         # no minus sign
    jal  x0, display_places
display_negative:
    sub  t0, x0, t0
    addi t1, x0, 0x40       # segment g = '-'
    sw   t1, 20(s5)
display_places:
    addi t3, x0, 0          # leading digit seen?
    lui  t1, 0x2
    addi t1, t1, 1808       # 10000 = 8192+1808
    addi t4, x0, 16         # HEX4
    jal  ra, emit_place
    addi t1, x0, 1000
    addi t4, x0, 12         # HEX3
    jal  ra, emit_place
    addi t1, x0, 100
    addi t4, x0, 8          # HEX2
    jal  ra, emit_place
    addi t1, x0, 10
    addi t4, x0, 4          # HEX1
    jal  ra, emit_place
    addi t1, x0, 1
    addi t4, x0, 0          # HEX0 (must display 0)
    jal  ra, emit_place
    jalr x0, 0(a7)

# t0 remaining magnitude, t1 decimal place value, t4 HEX offset.
# t3 tracks nonzero prefix. Save ra in a6 over nested encode call.
emit_place:
    addi t2, x0, 0          # digit = 0
emit_divide_loop:
    blt  t0, t1, emit_choose
    sub  t0, t0, t1
    addi t2, t2, 1
    jal  x0, emit_divide_loop
emit_choose:
    beq  t4, x0, emit_digit # ones always shown
    bne  t3, x0, emit_digit
    beq  t2, x0, emit_blank
emit_digit:
    addi t3, x0, 1
    addi a1, t2, 0
    addi a6, ra, 0
    jal  ra, encode_digit
    add  t5, s5, t4
    sw   a0, 0(t5)
    jalr x0, 0(a6)
emit_blank:
    add  t5, s5, t4
    sw   x0, 0(t5)
    jalr x0, 0(ra)

# Convert 0..9 decimal digit (a1) to active-HIGH HEX register pattern (a0).
# Segment bit indices: a=0,b=1,c=2,d=3,e=4,f=5,g=6.
encode_digit:
    addi a0, x0, 0x3F      # 0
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
    addi a0, x0, 0x6F      # 9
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
