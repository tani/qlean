"""Local simulation. Turn off SDK telemetry before the first QDK import."""

import os

os.environ["QDK_PYTHON_TELEMETRY"] = "none"
os.environ["QSHARP_PYTHON_TELEMETRY"] = "none"

from qdk import qsharp, telemetry

if telemetry.TELEMETRY_ENABLED:
    raise RuntimeError("QDK was already imported with telemetry enabled")

__all__ = ["qsharp"]
