"""Check realm artwork references and PNG dimensions without an Apple SDK."""
import json
import re
import struct
from pathlib import Path

root = Path(__file__).resolve().parents[1]
source = (root / "Shared/Core/CultivationRealm.swift").read_text()
names = set(re.findall(r'"(Fashi\w+)"', source))
if len(names) != 12:
    raise SystemExit(f"Expected 12 distinct realm images, got {len(names)}")
for app, size in [("PaceTranscend", (600, 900)), ("PaceTranscend Watch App", (240, 360))]:
    catalog = root / app / "Assets.xcassets"
    found = {d.stem for d in catalog.glob("Fashi*.imageset")}
    if found != names:
        raise SystemExit(f"{app}: mismatched names {found ^ names}")
    total = 0
    for name in sorted(names):
        folder = catalog / f"{name}.imageset"
        images = json.loads((folder / "Contents.json").read_text())["images"]
        image = next(x for x in images if x["scale"] == "2x")
        path = folder / image["filename"]
        with path.open("rb") as data:
            header = data.read(24)
        if header[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">II", header[16:]) != size:
            raise SystemExit(f"Unexpected format or size in {path}")
        total += path.stat().st_size
    print(f"{app}: {len(found)} images, {size}, {total:,} bytes")
