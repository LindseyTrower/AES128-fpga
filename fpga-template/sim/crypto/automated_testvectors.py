import os
import random
from Crypto.Cipher import AES   # pycryptodome is needed


<<<<<<< HEAD
MODE = "ctr"        # Which vectors to generate: "core" or "ctr"
NUM_VECTORS = 5     # Number of random vectors
=======
MODE = "core"        # Which vectors to generate: "core" or "ctr"
NUM_VECTORS = 5    # Number of random vectors
>>>>>>> 7031530d384ae5eb32723c914c0a479236fe2f87
MAX_LEN = 256       # CTR only: longest random message in bytes

def aes_ecb(key, data):
    return AES.new(key, AES.MODE_ECB).encrypt(data)

def aes_ctr(key, nonce, data):
    return AES.new(key, AES.MODE_CTR, nonce=b'', initial_value=nonce).encrypt(data)

def vector_path(name):
    script_dir = os.path.dirname(os.path.abspath(__file__))
    return os.path.join(script_dir, name)

def generate_core_vectors(num_vectors=NUM_VECTORS):
    filename = vector_path("core_vectors.txt")

    with open(filename, "w", newline="\n") as f:
        for _ in range(num_vectors):
            key = os.urandom(16)
            plaintext = os.urandom(16)
            ciphertext = aes_ecb(key, plaintext)

            f.write(f"{key.hex()} {plaintext.hex()} {ciphertext.hex()}\n")

    print(f"[SUCCESS] Generated {num_vectors} AES core test vectors in '{filename}'!")


def write_ctr_vector(f, nonce, length):
    key = os.urandom(16)
    plaintext = os.urandom(length)
    ciphertext = aes_ctr(key, nonce, plaintext)

    pad = (-length) % 16
    plaintext += b"\x00" * pad
    ciphertext += b"\x00" * pad

    num_blocks = len(plaintext) // 16
    last_bytes = length % 16
    if last_bytes == 0:
        last_bytes = 16

    f.write(f"{key.hex()} {nonce.hex()} {num_blocks} {last_bytes}\n")

    for i in range(num_blocks):
        start = i * 16
        end = start + 16
        f.write(f"{plaintext[start:end].hex()} {ciphertext[start:end].hex()}\n")


def generate_ctr_vectors(num_vectors=NUM_VECTORS):
    filename = vector_path("ctr_vectors.txt")
    with open(filename, "w", newline="\n") as f:
        for _ in range(num_vectors):
            write_ctr_vector(f, os.urandom(16), random.randint(1, MAX_LEN))

    total = num_vectors
    print(f"[SUCCESS] Generated {total} AES-CTR test vectors in '{filename}'!")


if __name__ == "__main__":
    if MODE == "core":
        generate_core_vectors()
    elif MODE == "ctr":
        generate_ctr_vectors()
    else:
        print('Unknown MODE')