# =============================================================================
# RV32I Bit Counter Application
# Target: Terasic DE10-Standard (Memory-Mapped I/O)
#
# ISA: RV32I base integer only (no M extension, no POPCOUNT instruction)
#
# Controls & I/O:
#   SW[9:0]     : Unsigned 10-bit input (0..1023)
#   KEY0        : Latch SW input
#   KEY2        : Count set bits & find highest set bit index
#   KEY3        : Clear state and displays
#   KEY1        : Unused
#   (KEY register is active-HIGH on press; board pins are active-LOW.)
#
# Outputs:
#   HEX1:HEX0   : Popcount in decimal (0..10), no leading zero
#   HEX2        : Index of highest set bit (0..9), or '-' when input is 0
#   HEX3..HEX7  : Blank
#   LEDR        : Latched input bit pattern
#   LEDG[0]     : Input latched flag
#   LEDG[2]     : Result ready flag
#   LEDB[0]     : Error flag (KEY2 pressed before KEY0 latch; shows 'Err')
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
    lui  s3, 0x40001        # HEX base  : 0x4000_1000
    addi s4, x0, 0          # Previous KEY state
    jal  ra, clear_all

# -----------------------------------------------------------------------------
# Main polling loop (edge-triggered KEY handling)
# -----------------------------------------------------------------------------
main_loop:
    lw   t0, 0(s1)
    andi t0, t0, 15
    xor  t1, t0, s4         # Changed KEY bits
    and  t1, t1, t0         # Rising edges only (0 -> 1)
    addi s4, t0, 0

    andi t2, t1, 8          # KEY3: clear (highest priority)
    bne  t2, x0, key_clear
    andi t2, t1, 1          # KEY0: latch SW input
    bne  t2, x0, capture_input
    andi t2, t1, 4          # KEY2: calculate
    bne  t2, x0, calculate
    jal  x0, main_loop

key_clear:
    jal  ra, clear_all
    jal  x0, main_loop

# -----------------------------------------------------------------------------
# Input latch & bit-count calculation
# -----------------------------------------------------------------------------
capture_input:
    lw   t0, 0(s0)
    andi s5, t0, 1023       # Mask SW[9:0]
    addi s6, x0, 1          # Input latched, result not ready
    addi s7, x0, 0          # Bit count
    addi s8, x0, -1         # Highest set bit sentinel
    sw   s5, 0(s2)          # LEDR = latched input bits
    sw   s6, 4(s2)          # LEDG[0] = 1
    sw   x0, 8(s2)          # Clear LEDB
    jal  ra, clear_hex
    jal  x0, main_loop

calculate:
    andi t0, s6, 1
    beq  t0, x0, calc_error
    addi t0, s5, 0          # Working copy of input
    addi t1, x0, 0          # Popcount accumulator
    addi t2, x0, 0          # Current bit index
    addi t3, x0, -1         # Highest set bit index (-1 = none)

count_loop:
    beq  t0, x0, count_done
    andi t4, t0, 1
    beq  t4, x0, skip_set
    addi t1, t1, 1
    addi t3, t2, 0
skip_set:
    srli t0, t0, 1
    addi t2, t2, 1
    jal  x0, count_loop

count_done:
    addi s7, t1, 0          # Save count (0..10)
    addi s8, t3, 0          # Save highest index (-1 or 0..9)
    ori  s6, s6, 4          # LEDG[2] = result ready
    sw   s5, 0(s2)          # Keep LEDR showing latched input
    sw   s6, 4(s2)
    sw   x0, 8(s2)
    jal  ra, display_result
    jal  x0, main_loop

# -----------------------------------------------------------------------------
# Error & clear routines
# -----------------------------------------------------------------------------
calc_error:
    sw   x0, 0(s2)
    addi t0, x0, 1
    sw   t0, 8(s2)          # LEDB[0] = error
    jal  ra, clear_hex
    addi t0, x0, 0x50       # 'r'
    sw   t0, 0(s3)
    sw   t0, 4(s3)
    addi t0, x0, 0x79       # 'E'
    sw   t0, 8(s3)
    jal  x0, main_loop

clear_all:
    addi s5, x0, 0
    addi s6, x0, 0
    addi s7, x0, 0
    addi s8, x0, -1
    sw   x0, 0(s2)
    sw   x0, 4(s2)
    sw   x0, 8(s2)
    # Inline HEX clear to preserve ra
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

# -----------------------------------------------------------------------------
# Seven-segment display helpers
# -----------------------------------------------------------------------------
# Displays popcount on HEX1:HEX0 and highest set bit index on HEX2.
# Preserves caller return address in s9 across nested calls.
display_result:
    addi s9, ra, 0
    jal  ra, clear_hex
    addi t0, s7, 0
    addi t1, x0, 10
    blt  t0, t1, count_units
    addi t0, t0, -10        # Only two-digit value possible is 10
    addi a1, x0, 1
    jal  ra, encode_digit
    sw   a0, 4(s3)          # HEX1 = '1'
count_units:
    addi a1, t0, 0
    jal  ra, encode_digit
    sw   a0, 0(s3)          # HEX0 = units digit (0..9)
    blt  s8, x0, no_set_bit
    addi a1, s8, 0
    jal  ra, encode_digit
    sw   a0, 8(s3)          # HEX2 = highest set bit index
    jalr x0, 0(s9)
no_set_bit:
    addi t0, x0, 0x40       # Segment g = '-' (no bit set)
    sw   t0, 8(s3)
    jalr x0, 0(s9)

# Input : a1 = decimal digit (0..9)
# Output: a0 = active-HIGH 7-segment pattern (inverted to active-LOW at top level)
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