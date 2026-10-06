"""
Suh-Devadas differential ring oscillator PUF model.
Reference: G. E. Suh & S. Devadas, IEEE DAC 2007.

Simulates silicon process variation (gate delay t_pd) across N oscillator pairs:
  f_A,i = f0 + delta_f_A,i + eta_A(t)
  f_B,i = f0 + delta_f_B,i + eta_B(t)
  Bit_i = 1 if Counter(f_A,i) > Counter(f_B,i) else 0
"""

import hashlib
import random
from typing import List


class SuhDevadasDifferentialROPUF:
    def __init__(self, physical_die_serial: str, num_bits: int = 128, nominal_freq_mhz: float = 150.0):
        self.serial = physical_die_serial
        self.num_bits = num_bits
        self.f0 = nominal_freq_mhz

        # Deterministic die seed modeling physical silicon manufacturing deviations
        seed_hash = int(hashlib.sha256(physical_die_serial.encode("utf-8")).hexdigest(), 16)
        die_rng = random.Random(seed_hash)

        # Static process variation per pair (sigma ~ 1.5 MHz)
        self.delta_f_a: List[float] = [die_rng.gauss(0.0, 1.5) for _ in range(num_bits)]
        self.delta_f_b: List[float] = [die_rng.gauss(0.0, 1.5) for _ in range(num_bits)]

    def evaluate_arbiter_key(self, temp_celsius: float = 25.0, vdd_volts: float = 1.2, noise_sigma: float = 0.05) -> bytes:
        """Sample frequencies and evaluate differential arbiter decisions."""
        # Environmental CMOS drift
        drift_factor = 1.0 - 0.0015 * (temp_celsius - 25.0) + 0.1 * (vdd_volts - 1.2)

        key_bits = []
        for i in range(self.num_bits):
            f_inst_a = (self.f0 + self.delta_f_a[i]) * drift_factor + random.gauss(0.0, noise_sigma)
            f_inst_b = (self.f0 + self.delta_f_b[i]) * drift_factor + random.gauss(0.0, noise_sigma)

            arbiter_bit = 1 if f_inst_a > f_inst_b else 0
            key_bits.append(arbiter_bit)

        key_bytes = bytearray(self.num_bits // 8)
        for idx, bit in enumerate(key_bits):
            if bit:
                key_bytes[idx // 8] |= (1 << (7 - (idx % 8)))

        return bytes(key_bytes)


def hamming_distance(vec_a: bytes, vec_b: bytes) -> int:
    """Number of differing bits between two byte strings."""
    dist = 0
    for byte_a, byte_b in zip(vec_a, vec_b):
        dist += bin(byte_a ^ byte_b).count("1")
    return dist
