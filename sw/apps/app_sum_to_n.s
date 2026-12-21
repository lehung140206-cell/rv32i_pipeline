# =============================================================================
# RV32I Sum-to-N Application
# Target: Terasic DE10-Standard (Memory-Mapped I/O)
#
# ISA: RV32I base integer only (no M extension, no mul/div instructions)
#
# Controls & I/O:
#   SW[9:0]     : Unsigned N (0..1023); computes S = 1 + 2 + ... + N (S=0 if N=0)
#   KEY0        : Latch N from SW
#   KEY2        : Calculate sum
#   KEY3        : Clear state and displays
#   KEY1        : Unused
#   (KEY register is active-HIGH on press; board pins are active-LOW.)
#
# Outputs:
#   HEX5..HEX0  : Sum in decimal (up to 6 digits, leading zeroes blanked, 0 shown)
#   HEX7..HEX6  : Blank
#   HEX2..HEX0  : Displays 'Err' if KEY2 is pressed before latching N
#   LEDR        : Low 32 bits of sum
#   LEDG[0]     : N latched flag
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
    lui  s3, 0x40001        # HEX base  : 0x4000_1000
    addi s4, x0, 0          # Previous KEY state
    jal  ra, clear_all

# -----------------------------------------------------------------------------
# Main polling loop (edge-triggered KEY handling)
# -----------------------------------------------------------------------------
main_loop:
    lw   t0, 0(s1)
    andi t0, t0, 15         # KEY[3:0] only
    xor  t1, t0, s4         # Changed KEY bits
    and  t1, t1, t0         # Rising edges only (0 -> 1)
    addi s4, t0, 0

    andi t2, t1, 8          # KEY3: clear (highest priority)
    bne  t2, x0, key_clear
    andi t2, t1, 1          # KEY0: latch N
    bne  t2, x0, capture_n
    andi t2, t1, 4          # KEY2: calculate sum
    bne  t2, x0, calculate
    jal  x0, main_loop

key_clear:
    jal  ra, clear_all
    jal  x0, main_loop

# -----------------------------------------------------------------------------
# Input latch & summation
# -----------------------------------------------------------------------------
capture_n:
    lw   t0, 0(s0)
    andi s5, t0, 1023       # Unsigned SW[9:0]
    addi s6, x0, 1          # N latched; invalidate previous result
    addi s7, x0, 0
    sw   x0, 0(s2)          # Clear LEDR
    sw   s6, 4(s2)          # LEDG[0] = 1
    sw   x0, 8(s2)          # Clear LEDB
    jal  ra, clear_hex
    jal  x0, main_loop

calculate:
    andi t0, s6, 1
    beq  t0, x0, calc_error # Require KEY0 latch before calculation
    addi t0, x0, 0          # Running sum
    addi t1, s5, 0          # Down-counter n

sum_loop:
    beq  t1, x0, sum_done
    add  t0, t0, t1         # S += n
    addi t1, t1, -1
    jal  x0, sum_loop

sum_done:
    addi s7, t0, 0          # Max 523776 for N=1023 (no overflow)
    ori  s6, s6, 4          # LEDG[2]: result ready
    sw   s7, 0(s2)          # LEDR = sum
    sw   s6, 4(s2)
    sw   x0, 8(s2)
    addi a0, s7, 0
    jal  ra, display_decimal
    jal  x0, main_loop

# -----------------------------------------------------------------------------
# Error & clear routines
# -----------------------------------------------------------------------------
calc_error:
    sw   x0, 0(s2)
    addi t0, x0, 1
    sw   t0, 8(s2)          # LEDB[0] = error
    jal  ra, clear_hex
    addi t0, x0, 0x50       # 'r' (segments e, g)
    sw   t0, 0(s3)
    sw   t0, 4(s3)
    addi t0, x0, 0x79       # 'E'
    sw   t0, 8(s3)