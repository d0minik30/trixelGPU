def prepare(out):
    # The same values as the function 'pattern' in the testbench
    (out / "first_10.mem").write_text("".join(f"{(i * 37 + 5) % 4096:012b}\n" for i in range(10)))
