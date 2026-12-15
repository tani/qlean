"""Lean 4.36.0 leanexport Std, including all imported declarations."""

from qlean.profile_init import fingerprints

INVENTORY = "b9d6f5ed2535d8f0818b1be98c5272280e0d146a9d6e1db3bd31fb8fde937ffc"
PRIMITIVES = "9bee3b02a5379ce99c0d34952f3a0b1c5737e3d7614b74d14db0cacb717367a7"


def verify(e):
    if e.serial != 99306 or len(e.tasks) != 100966:
        raise ValueError("incomplete or different Std export")
    inv, base = fingerprints(e)
    if inv != INVENTORY:
        raise ValueError("unexpected Std declaration inventory")
    if base != PRIMITIVES:
        raise ValueError("trusted Std primitive signature or rule changed")
