# =============================================================================
# RV32I Signed Integer Calculator Application
# Target: Terasic DE10-Standard (Memory-Mapped I/O)
#
# ISA: RV32I base integer only (no M extension, no IMEM lookup tables via LSU)
#
# Controls & I/O:
#   SW[7:0]     : Signed two's-complement operand (-128..127)
#   SW[9:8]     : Operation select (00 = ADD, 01 = SUB, 10 = MUL, 11 = DIV)
#   KEY0        : Latch operand A
#   KEY1        : Latch operand B
#   KEY2        : Execute selected operation
#   KEY3        : Clear state and displays
#   (KEY register is active-HIGH on press; board pins are active-LOW.)
#
# Outputs:
#   HEX4..HEX0  : Result in decimal (up to 5 digits)
#   HEX5        : Minus sign ('-') when negative, blank otherwise
#   HEX2..HEX0  : Displays 'Err' on missing operand or divide-by-zero
#   LEDR        : Low 32 bits of result
#   LEDG[0]     : Operand A latched flag
#   LEDG[1]     : Operand B latched flag
#   LEDG[2]     : Result ready flag
#   LEDB[0]     : Error flag
#
# Note: Performs rising-edge detection on KEY inputs; hardware/wrapper
#       debouncing is expected on physical switches.
# =============================================================================

.option norvc
.section .text
.globl _start

_start:
    lui  s0, 0x40002        # SW base   : 0x4000_2000
    lui  s1, 0x40003        # KEY base  : 0x4000_3000
    lui  s2, 0x40000        # LED base  : 0x4000_0000
    lui  s5, 0x40001        # HEX base  : 0x4000_1000
    addi s6, x0, 0          # Previous KEY state
    jal  ra, clear_all

# -----------------------------------------------------------------------------
# Main polling loop (edge-triggered KEY handling)
# -----------------------------------------------------------------------------
main_loop:
    lw   t0, 0(s1)
    andi t0, t0, 15         # KEY[3:0] only
    xor  t1, t0, s6         # Changed KEY bits
    and  t1, t1, t0         # Rising edges only (0 -> 1)
    addi s6, t0, 0

    andi t2, t1, 8          # KEY3: clear (highest priority)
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

# -----------------------------------------------------------------------------
# Operand latching
# -----------------------------------------------------------------------------
capture_a:
    lw   t0, 0(s0)
    slli t0, t0, 24
    srai s7, t0, 24         # Sign-extend SW[7:0] to 32 bits
    andi s9, s9, 3          # Clear result-ready flag
    ori  s9, s9, 1          # LEDG[0]: A ready
    sw   s9, 4(s2)
    sw   x0, 0(s2)
    sw   x0, 8(s2)
    jal  ra, clear_hex
    jal  x0, main_loop

capture_b:
    lw   t0, 0(s0)
    slli t0, t0, 24
    srai s8, t0, 24         # Sign-extend SW[7:0] to 32 bits
    andi s9, s9, 3          # Clear result-ready flag
    ori  s9, s9, 2          # LEDG[1]: B ready
    sw   s9, 4(s2)
    sw   x0, 0(s2)
    sw   x0, 8(s2)
    jal  ra, clear_hex
    jal  x0, main_loop

# -----------------------------------------------------------------------------
# Operation dispatch & arithmetic routines
# -----------------------------------------------------------------------------
calculate:
    andi t0, s9, 3
    addi t1, x0, 3
    bne  t0, t1, calc_error # Require both A and B latched
    lw   t0, 0(s0)          # Sample current SW[9:8] opcode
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

# Shift-and-add multiplication (low 32 bits exact for signed 8-bit operands)
calc_mul:
    addi t0, s7, 0          # Shifted multiplicand
    addi t1, s8, 0          # Multiplier (unsigned bit scan)
    addi t2, x0, 0          # Accumulator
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

# Signed division via repeated subtraction (truncates toward zero)
calc_div:
    beq  s8, x0, calc_error
    addi t0, s7, 0          # Dividend
    addi t1, s8, 0          # Divisor
    addi t2, x0, 0          # Quotient sign (0 = positive, 1 = negative)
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
    addi t3, x0, 0          # Quotient magnitude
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
    addi s11, a0, 0         # Save signed result
    ori  s9, s9, 4          # LEDG[2]: result ready
    sw   s11, 0(s2)         # LEDR = result low 32 bits
    sw   s9, 4(s2)
    sw   x0, 8(s2)
    jal  ra, display_decimal
    jal  x0, main_loop

# -----------------------------------------------------------------------------
# Error & clear routines
# -----------------------------------------------------------------------------
calc_error:
    andi s9, s9, 3          # Clear result-ready flag
    sw   x0, 0(s2)
    sw   s9, 4(s2)
    addi t0, x0, 1
    sw   t0, 8(s2)          # LEDB[0] = error
    jal  ra, clear_hex
    addi t0, x0, 0x50       # 'r'
    sw   t0, 0(s5)
    sw   t0, 4(s5)
    addi t0, x0, 0x79       # 'E'
    sw   t0, 8(s5)
    jal  x0, main_loop

# Clears state and displays while preserving s6 (prevents retrigger while KEY3 is held)
clear_all:
    addi s7, x0, 0          # A
    addi s8, x0, 0          # B
    addi s9, x0, 0          # Flags
    addi s10, x0, 0         # Selected operation
    addi s11, x0, 0         # Result
    sw   x0, 0(s2)
    sw   x0, 4(s2)
    sw   x0, 8(s2)
    # Inline HEX clear to preserve ra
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

# -----------------------------------------------------------------------------
# Seven-segment decimal display helpers
# -----------------------------------------------------------------------------
# Displays signed result from a0 on HEX4..HEX0 (max magnitude 16384),
# with '-' on HEX5 when negative.
display_decimal:
    addi a7, ra, 0          # Save caller return address
    addi t0, a0, 0          # Working magnitude
    blt  t0, x0, display_negative
    sw   x0, 20(s5)         # HEX5 blank
    jal  x0, display_places
display_negative:
    sub  t0, x0, t0
    addi t1, x0, 0x40       # Segment g = '-'
    sw   t1, 20(s5)
display_places:
    addi t3, x0, 0          # Leading nonzero digit seen flag
    lui  t1, 0x2
    addi t1, t1, 1808       # 10000 = 8192 + 1808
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
    addi t4, x0, 0          # HEX0 (always displayed)
    jal  ra, emit_place
    jalr x0, 0(a7)

# Inputs: t0 = remaining magnitude, t1 = place value, t4 = HEX byte offset.
# t3 tracks whether a nonzero digit has already been emitted.
emit_place:
    addi t2, x0, 0
emit_divide_loop:
    blt  t0, t1, emit_choose
    sub  t0, t0, t1
    addi t2, t2, 1
    jal  x0, emit_divide_loop
emit_choose:
    beq  t4, x0, emit_digit # Always display units place
    bne  t3, x0, emit_digit
    beq  t2, x0, emit_blank
emit_digit:
    addi t3, x0, 1
    addi a1, t2, 0
    addi a6, ra, 0          # Save ra across nested encode call
    jal  ra, encode_digit
    add  t5, s5, t4
    sw   a0, 0(t5)
    jalr x0, 0(a6)
emit_blank:
    add  t5, s5, t4
    sw   x0, 0(t5)
    jalr x0, 0(ra)

# Input : a1 = decimal digit (0..9)
# Output: a0 = active-HIGH 7-segment pattern (bit order: g=6 .. a=0)
encode_digit:
    addi a0, x0, 0x3F       # 0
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
    addi a0, x0, 0x6F       # 9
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