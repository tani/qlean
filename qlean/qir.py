"""Compile the 4-region counterexample circuit, including readout, to QIR."""

import shutil
import tempfile
from pathlib import Path

from qlean import ROOT
from qlean.qdk_local import qsharp
from qlean.quantum import Equation


def main():
    with tempfile.TemporaryDirectory() as folder:
        project = Path(folder)
        (project / "src").mkdir()
        # Include only the unitary operations and raw measurements.
        public = (
            (ROOT / "src/Quantum.qs").read_text().split("    operation SearchMask(")[0]
        )
        (project / "src/Quantum.qs").write_text(public + "}\n")
        shutil.copy(ROOT / "qsharp.json", project / "qsharp.json")
        qsharp.init(project_root=folder, target_profile=qsharp.TargetProfile.Base)
        from qdk.code import QLean

        circuit = Equation("Mu0,u1", "u0").synthesize()
        data = qsharp.compile(QLean.SearchRaw, *circuit.args, 1)
        print(str(data))


if __name__ == "__main__":
    main()
