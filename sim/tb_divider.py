import random

BITS = {"small": (8, 5), "scale": (32, 18), "depth": (51, 36)}  # numerator, denominator
RUNS = {name: {"NUMERATOR_BITS": n, "DENOMINATOR_BITS": d} for name, (n, d) in BITS.items()}


def cases(name):
    n_bits, d_bits = BITS[name]
    n_max, d_max = (1 << n_bits) - 1, (1 << d_bits) - 1
    rng = random.Random(12)
    special = [(a, b) for a in (0, 1, 2, n_max - 1, n_max) for b in (0, 1, 2, 3, d_max - 1, d_max)]
    # Random lengths too, otherwise nearly all numbers would be huge
    return special + [(rng.getrandbits(rng.randint(1, n_bits)), rng.getrandbits(rng.randint(1, d_bits)))
                      for _ in range(400)]


def prepare(out):
    n_bits, d_bits = BITS[out.name]
    (out / "divisions.txt").write_text(
        "".join(f"{a:0{n_bits}b} {b:0{d_bits}b}\n" for a, b in cases(out.name)))


def check(out):
    got = [int(line, 2) for line in (out / "results.txt").read_text().split()]
    for (a, b), quotient in zip(cases(out.name), got, strict=True):
        if b:  # a division by zero only has to end
            assert quotient == a // b, f"{a} / {b} = {a // b}, got {quotient}"
