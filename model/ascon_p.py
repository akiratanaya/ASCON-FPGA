"""
Ascon-p permutation core (NIST SP 800-232).
State: 5 x 64-bit words S = (x0, x1, x2, x3, x4).
Sub-layers:
  - Constant addition (p_C)
  - Bit-sliced Chi substitution (p_S)
  - Linear coordinate diffusion (p_L)
"""

from typing import List

MASK64 = 0xFFFFFFFFFFFFFFFF

# Round constants c_r (NIST SP 800-232 Table 5)
ROUND_CONSTANTS = [
    0xF0, 0xE1, 0xD2, 0xC3, 0xB4, 0xA5, 0x96, 0x87, 0x78, 0x69, 0x5A, 0x4B
]

# Rotation constants for linear diffusion (Sigma_0 .. Sigma_4)
ROTATION_CONSTANTS = [
    (19, 28),  # Sigma_0 (x0)
    (61, 39),  # Sigma_1 (x1)
    (1,  6),   # Sigma_2 (x2)
    (10, 17),  # Sigma_3 (x3)
    (7,  41)   # Sigma_4 (x4)
]


def rotr64(x: int, n: int) -> int:
    """Circular right shift 64-bit."""
    return ((x >> n) | ((x & ((1 << n) - 1)) << (64 - n))) & MASK64


def constant_addition_pc(s: List[int], r: int) -> None:
    """p_C: Add round constant c_r to word x2."""
    s[2] ^= ROUND_CONSTANTS[r]


def bitsliced_chi_substitution_ps(s: List[int]) -> None:
    """
    p_S: Algebraic bit-sliced Chi mapping.
    Calculates 64 5-bit S-boxes in parallel using degree-2 boolean logic.
    """
    # Input affine transform
    s[0] ^= s[4]
    s[4] ^= s[3]
    s[2] ^= s[1]

    # Non-linear Chi mapping
    t0 = (~s[0] & s[1]) & MASK64
    t1 = (~s[1] & s[2]) & MASK64
    t2 = (~s[2] & s[3]) & MASK64
    t3 = (~s[3] & s[4]) & MASK64
    t4 = (~s[4] & s[0]) & MASK64

    s[0] ^= t1
    s[1] ^= t2
    s[2] ^= t3
    s[3] ^= t4
    s[4] ^= t0

    # Output affine transform
    s[1] ^= s[0]
    s[0] ^= s[4]
    s[3] ^= s[2]
    s[2] ^= MASK64  # NOT x2


def linear_diffusion_pl(s: List[int]) -> None:
    """
    p_L: Multi-word coordinate diffusion mapping.
    Sigma_i(xi) = xi ^ ROTR(xi, r0) ^ ROTR(xi, r1)
    """
    for i in range(5):
        r1, r2 = ROTATION_CONSTANTS[i]
        s[i] ^= rotr64(s[i], r1) ^ rotr64(s[i], r2)


def ascon_round(s: List[int], r: int) -> None:
    """Single round execution: p = p_L o p_S o p_C."""
    constant_addition_pc(s, r)
    bitsliced_chi_substitution_ps(s)
    linear_diffusion_pl(s)


def ascon_p(s: List[int], rounds: int = 12) -> None:
    """
    Ascon-p[rounds] permutation.
    rounds = 12 for initialization & finalization (p^a).
    rounds = 8 for intermediate data processing (p^b).
    """
    assert rounds in (12, 8, 6), f"Invalid round count: {rounds}"
    start_round = 12 - rounds
    for r in range(start_round, 12):
        ascon_round(s, r)
