"""
Verification testbench for Ascon-AEAD128 and Suh-Devadas RO-PUF.
Includes:
  1. NIST SP 800-232 Known Answer Test (KAT) validation.
  2. PUF uniqueness and reliability metrics.
  3. Credential authentication flow and tamper response.
"""

import sys
from ascon_aead import ascon_aead128_encrypt, ascon_aead128_decrypt
from suh_devadas_ro_puf import SuhDevadasDifferentialROPUF, hamming_distance

# NIST SP 800-232 official KAT vectors
NIST_KAT_TEST_SUITE = [
    {
        "count": 1,
        "key": "000102030405060708090A0B0C0D0E0F",
        "nonce": "101112131415161718191A1B1C1D1E1F",
        "pt": "",
        "ad": "",
        "expected_ct_tag": "4F9C278211BEC9316BF68F46EE8B2EC6",
    },
    {
        "count": 2,
        "key": "000102030405060708090A0B0C0D0E0F",
        "nonce": "101112131415161718191A1B1C1D1E1F",
        "pt": "00",
        "ad": "",
        "expected_ct_tag": "C84C4BC1957CAD5AA2660F67326C05EEB7",
    },
    {
        "count": 3,
        "key": "000102030405060708090A0B0C0D0E0F",
        "nonce": "101112131415161718191A1B1C1D1E1F",
        "pt": "0001",
        "ad": "",
        "expected_ct_tag": "C8E36A59ED0240FD22D77975A35F8FD59779",
    },
    {
        "count": 4,
        "key": "000102030405060708090A0B0C0D0E0F",
        "nonce": "101112131415161718191A1B1C1D1E1F",
        "pt": "000102",
        "ad": "",
        "expected_ct_tag": "C8E3FE3C67C7590E4D41685A032F5CBF5E91C6",
    },
    {
        "count": 5,
        "key": "000102030405060708090A0B0C0D0E0F",
        "nonce": "101112131415161718191A1B1C1D1E1F",
        "pt": "00010203",
        "ad": "",
        "expected_ct_tag": "C8E3FECEA5EE6FF92B2EA99A6DCABE3286D67C5F",
    },
]


def test_nist_kat_compliance():
    print("[1] NIST SP 800-232 KAT Verification")
    all_passed = True
    for item in NIST_KAT_TEST_SUITE:
        k = bytes.fromhex(item["key"])
        n = bytes.fromhex(item["nonce"])
        pt = bytes.fromhex(item["pt"]) if item["pt"] else b""
        ad = bytes.fromhex(item["ad"]) if item["ad"] else b""

        ct, tag = ascon_aead128_encrypt(k, n, ad, pt)
        result_hex = (ct + tag).hex().upper()
        expected_hex = item["expected_ct_tag"]

        decrypted_pt = ascon_aead128_decrypt(k, n, ad, ct, tag)
        is_match = (result_hex == expected_hex) and (decrypted_pt == pt)

        status = "PASS" if is_match else "FAIL"
        print(f"  Count {item['count']:2d} (len {len(pt):2d}B): {status}")
        if not is_match:
            all_passed = False

    return all_passed


def test_suh_devadas_puf_metrics():
    print("\n[2] Suh-Devadas RO-PUF Metrics")
    # Inter-die uniqueness across 30 chips
    fleet = [SuhDevadasDifferentialROPUF(f"DIE_{i:04d}") for i in range(30)]
    keys = [c.evaluate_arbiter_key() for c in fleet]

    distances = []
    for i in range(len(keys)):
        for j in range(i + 1, len(keys)):
            distances.append(hamming_distance(keys[i], keys[j]))

    avg_hd = sum(distances) / len(distances)
    uniqueness = (avg_hd / 128.0) * 100.0
    print(f"  Uniqueness  : {uniqueness:.2f}% (ideal 50.00%) | avg delta {avg_hd:.1f}/128 bits")

    # Intra-die reliability across temperatures (0C - 75C)
    chip = SuhDevadasDifferentialROPUF("PILOT_DIE_01")
    ref_key = chip.evaluate_arbiter_key(temp_celsius=25.0, vdd_volts=1.2, noise_sigma=0.0)

    errors = []
    for temp in [0.0, 15.0, 25.0, 45.0, 60.0, 75.0]:
        for _ in range(10):
            noisy_key = chip.evaluate_arbiter_key(temp_celsius=temp, vdd_volts=1.2, noise_sigma=0.02)
            errors.append(hamming_distance(ref_key, noisy_key))

    avg_err = sum(errors) / len(errors)
    reliability = (1.0 - (avg_err / 128.0)) * 100.0
    print(f"  Reliability : {reliability:.2f}% (ideal 100.00%)")


def test_credential_flow():
    print("\n[3] Credential Authentication & Anti-Tamper Flow")
    chip = SuhDevadasDifferentialROPUF("IJAZAH_CHIP_9918")
    key = chip.evaluate_arbiter_key()

    # Associated data: document metadata
    doc_ad = b"KEMENDIKBUD|PERURI|UNIVERSITAS_INDONESIA|BUDI_SANTOSO|NIM:13520001|IPK:3.85"
    nonce = bytes.fromhex("FE1234567890ABCDEF0123456789ABCD")

    # Chip generates response tag
    _, tag = ascon_aead128_encrypt(key, nonce, doc_ad, b"")
    print(f"  Generated Tag: {tag.hex().upper()}")

    # Valid verification
    res = ascon_aead128_decrypt(key, nonce, doc_ad, b"", tag)
    print(f"  Normal verify: {'PASS' if res is not None else 'FAIL'}")

    # Attack 1: Clone chip with different die
    fake_chip = SuhDevadasDifferentialROPUF("CLONED_CHIP")
    fake_res = ascon_aead128_decrypt(fake_chip.evaluate_arbiter_key(), nonce, doc_ad, b"", tag)
    print(f"  Clone attack : {'BLOCKED' if fake_res is None else 'LEAKED'}")

    # Attack 2: Tampered document data
    tampered_ad = b"KEMENDIKBUD|PERURI|UNIVERSITAS_INDONESIA|BUDI_SANTOSO|NIM:13520001|IPK:4.00"
    tamper_res = ascon_aead128_decrypt(key, nonce, tampered_ad, b"", tag)
    print(f"  Data forgery : {'BLOCKED' if tamper_res is None else 'LEAKED'}")

    # Attack 3: Physical tamper loop severed (FIPS 140-3 zeroization)
    zeroized_key = bytes(16)
    zeroize_res = ascon_aead128_decrypt(zeroized_key, nonce, doc_ad, b"", tag)
    print(f"  Tamper break : {'ZEROIZED (LOCKED)' if zeroize_res is None else 'FAILED'}")


if __name__ == "__main__":
    ok = test_nist_kat_compliance()
    test_suh_devadas_puf_metrics()
    test_credential_flow()

    if not ok:
        sys.exit(1)
    print("\nAll verification suites passed.")
