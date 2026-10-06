"""
Ascon-AEAD128 duplex sponge authenticated encryption (NIST SP 800-232 Section 4.1).
Key length: 128-bit
Nonce length: 128-bit
Rate: 128-bit (x0, x1)
Capacity: 192-bit (x2, x3, x4)
Tag length: 128-bit
"""

from typing import Tuple, Optional
from ascon_p import ascon_p, MASK64


def bytes_to_int_le(b: bytes) -> int:
    """Byte sequence to 64-bit unsigned integer (little-endian per NIST SP 800-232)."""
    return int.from_bytes(b, "little")


def int_to_bytes_le(val: int, nbytes: int = 8) -> bytes:
    """64-bit integer to byte sequence (little-endian)."""
    return (val & MASK64).to_bytes(nbytes, "little")


def bytes_to_sponge_state(data: bytes) -> list:
    """Load 40 bytes into 5 64-bit words [x0, x1, x2, x3, x4]."""
    assert len(data) == 40
    return [bytes_to_int_le(data[8 * i : 8 * (i + 1)]) for i in range(5)]


def duplex_sponge_initialize(key: bytes, nonce: bytes) -> list:
    """Phase 1: State initialization S <- p^12(IV || K || N) ^ (0^192 || K)."""
    assert len(key) == 16, "Key must be 16 bytes (128 bits)"
    assert len(nonce) == 16, "Nonce must be 16 bytes (128 bits)"

    # IV Ascon-AEAD128: 0x00001000808c0001
    iv = bytes([1, 0, (8 << 4) + 12]) + (128).to_bytes(2, "little") + bytes([16, 0, 0])
    s = bytes_to_sponge_state(iv + key + nonce)

    ascon_p(s, rounds=12)

    k0 = bytes_to_int_le(key[0:8])
    k1 = bytes_to_int_le(key[8:16])
    s[3] ^= k0
    s[4] ^= k1

    return s


def duplex_sponge_absorb_ad(s: list, ad: bytes) -> None:
    """Phase 2: Associated data absorption, 128-bit rate, domain separation x4 ^= 1<<63."""
    rate = 16
    if len(ad) > 0:
        pad_len = rate - (len(ad) % rate) - 1
        ad_padded = ad + b"\x01" + (b"\x00" * pad_len)

        for block in range(0, len(ad_padded), rate):
            s[0] ^= bytes_to_int_le(ad_padded[block : block + 8])
            s[1] ^= bytes_to_int_le(ad_padded[block + 8 : block + 16])
            ascon_p(s, rounds=8)

    s[4] ^= 1 << 63


def duplex_sponge_encrypt_pt(s: list, pt: bytes) -> bytes:
    """Phase 3: Plaintext absorption and ciphertext squeezing."""
    rate = 16
    p_lastlen = len(pt) % rate
    pad_len = rate - p_lastlen - 1
    pt_padded = pt + b"\x01" + (b"\x00" * pad_len)

    ciphertext = bytearray()
    for block in range(0, len(pt_padded) - rate, rate):
        s[0] ^= bytes_to_int_le(pt_padded[block : block + 8])
        s[1] ^= bytes_to_int_le(pt_padded[block + 8 : block + 16])
        ciphertext += int_to_bytes_le(s[0], 8) + int_to_bytes_le(s[1], 8)
        ascon_p(s, rounds=8)

    block = len(pt_padded) - rate
    s[0] ^= bytes_to_int_le(pt_padded[block : block + 8])
    s[1] ^= bytes_to_int_le(pt_padded[block + 8 : block + 16])
    last_block = int_to_bytes_le(s[0], 8) + int_to_bytes_le(s[1], 8)
    ciphertext += last_block[:p_lastlen]

    return bytes(ciphertext)


def duplex_sponge_decrypt_ct(s: list, ct: bytes) -> bytes:
    """Phase 3: Ciphertext processing and plaintext reconstruction."""
    rate = 16
    c_lastlen = len(ct) % rate
    pad_len = rate - c_lastlen
    ct_padded = ct + (b"\x00" * pad_len)

    plaintext = bytearray()
    for block in range(0, len(ct_padded) - rate, rate):
        ci0 = bytes_to_int_le(ct_padded[block : block + 8])
        ci1 = bytes_to_int_le(ct_padded[block + 8 : block + 16])
        plaintext += int_to_bytes_le(s[0] ^ ci0, 8) + int_to_bytes_le(s[1] ^ ci1, 8)
        s[0] = ci0
        s[1] = ci1
        ascon_p(s, rounds=8)

    block = len(ct_padded) - rate
    ci0 = bytes_to_int_le(ct_padded[block : block + 8])
    ci1 = bytes_to_int_le(ct_padded[block + 8 : block + 16])
    recovered = int_to_bytes_le(s[0] ^ ci0, 8) + int_to_bytes_le(s[1] ^ ci1, 8)
    plaintext += recovered[:c_lastlen]

    c_mask = (b"\x00" * c_lastlen) + (b"\xFF" * (rate - c_lastlen))
    c_padx = (b"\x00" * c_lastlen) + b"\x01" + (b"\x00" * (rate - c_lastlen - 1))
    s[0] = (s[0] & bytes_to_int_le(c_mask[0:8])) ^ ci0 ^ bytes_to_int_le(c_padx[0:8])
    s[1] = (s[1] & bytes_to_int_le(c_mask[8:16])) ^ ci1 ^ bytes_to_int_le(c_padx[8:16])

    return bytes(plaintext)


def duplex_sponge_finalize(s: list, key: bytes) -> bytes:
    """Phase 4: Finalization and 128-bit authentication tag generation."""
    k0 = bytes_to_int_le(key[0:8])
    k1 = bytes_to_int_le(key[8:16])

    s[2] ^= k0
    s[3] ^= k1

    ascon_p(s, rounds=12)

    tag0 = s[3] ^ k0
    tag1 = s[4] ^ k1

    return int_to_bytes_le(tag0, 8) + int_to_bytes_le(tag1, 8)


def ascon_aead128_encrypt(key: bytes, nonce: bytes, ad: bytes, pt: bytes) -> Tuple[bytes, bytes]:
    """Ascon-AEAD128 encryption: returns (ciphertext, tag)."""
    s = duplex_sponge_initialize(key, nonce)
    duplex_sponge_absorb_ad(s, ad)
    ciphertext = duplex_sponge_encrypt_pt(s, pt)
    tag = duplex_sponge_finalize(s, key)
    return ciphertext, tag


def ascon_aead128_decrypt(key: bytes, nonce: bytes, ad: bytes, ct: bytes, tag: bytes) -> Optional[bytes]:
    """Ascon-AEAD128 decryption: returns plaintext if tag is valid, else None."""
    s = duplex_sponge_initialize(key, nonce)
    duplex_sponge_absorb_ad(s, ad)
    plaintext = duplex_sponge_decrypt_ct(s, ct)
    computed_tag = duplex_sponge_finalize(s, key)

    if computed_tag == tag:
        return plaintext
    return None
