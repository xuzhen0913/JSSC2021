"""Compare generated decks against the simulated versions without a PDK."""
import hashlib
import os
import re

os.environ.pop("TS65_MODEL", None)
import sar65

reference = {
    "gear64": "d0e5488af348d3b1aa177e3942d09a4d0c1474809d4766b1d6a85c8a0c9ba22a",
    "mos_logic": "651e166f11dc4d6c519870a861f1c1ad524ac70805e350c8055c9c6dc4671b60",
    "cmp": "6e1b85fa96327b5e602fbac386339db449ba46f3b85f9494f759b687f4072d40",
    "mos_ideal": "a383141376f218aaa24361614a7d8273f27b08e284bd8251213af02529d66b33",
    "mom8": "3ae9113078b104cd3a60097791a1d2fab82392a2604a8a4ee326c58c33dc00a7",
    "mom10": "0132c06e3b843e0924a3dad6ae8e7faa2d4f6866253e6a12852f20896838016d",
}
for name, deck in sar65.decks().items():
    assert hashlib.sha256(deck.encode()).hexdigest() == reference[name], name

for line in sar65.logic.splitlines():
    if not line.startswith(("subckt ", "ends ", "X")):
        assert re.search(r"\) [np]ch_mac ", line), line

for n, width in [(8, 16), (10, 24)]:
    modules = sar65.logic + sar65.cmp + sar65.mom(n, width)
    caps = []
    for inst, cell, props in sar65.cells(modules):
        if cell == "crtmom":
            assert int(props["nh"]) == int(props["nv"]) == n
            caps.append(int(props["m"]))
        else:
            assert cell in ("nch_mac", "pch_mac")
            assert int(props["w"][:-1]) <= 1000
            assert int(props["wf"][:-1]) == int(props["w"][:-1]) * int(props["fingers"])
    assert caps == [512, 1, 256, 128, 64, 32, 16, 8, 4, 2, 1] * 2
    assert sar65.draw(modules).count("schCheck(cv)") == 6

print("Verified six Spectre decks, static logic, finger geometry and capacitor banks.")
