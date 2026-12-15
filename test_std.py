"""Positive and negative controls for the product comparison in Equality.qs."""

from pathlib import Path
from tempfile import TemporaryDirectory

from check import ROOT, build, native, qdk_kernel
from export import Export
from quantum import Oracle


def exercise(name, before, after, declaration, q):
    source = ROOT / "tests/std" / (name + ".ndjson")
    with TemporaryDirectory() as directory:
        data = source.read_bytes()
        old = f'"natVal":"{before}"'.encode()
        new = f'"natVal":"{after}"'.encode()
        if data.count(old) != 1:
            raise ValueError("ambiguous literal")
        damaged = Path(directory) / "damaged.ndjson"
        damaged.write_bytes(data.replace(old, new))
        for engine, oracle in [("native", None), ("quantum", Oracle(q))]:
            print(
                name, engine, native(Export(masks=not oracle).read(source), 2, oracle)
            )
            try:
                native(Export(masks=not oracle).read(damaged), 2, oracle)
            except ValueError as err:
                if declaration not in str(err) or "type mismatch" not in str(err):
                    raise
                print(name, engine, before, "->", after, "REJECT", err)
            else:
                raise AssertionError("accepted a false equality")


if __name__ == "__main__":
    build()
    build("hybrid")
    q = qdk_kernel()
    exercise("Time", 3600000000000, 3600000000001, "ofHours._proof_1", q)
    exercise("Product", 14, 15, "ProductProbe.natural", q)
    print("PASS both backends, two valid and two damaged inputs each")
