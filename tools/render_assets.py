#!/usr/bin/env python3
"""Merge the five editable Interlagos SVG layers and rasterize the site art.

Layer order is contractual: terrain, infrastructure, buildings, track,
markings.  Each source SVG must use the same viewBox.  The combined SVG keeps
one group per layer and namespaces IDs so identically named internal pieces
in different editable layers cannot collide.
"""

from __future__ import annotations

import re
import shutil
import struct
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "circuits" / "interlagos"
LAYERS = ("terrain", "infrastructure", "buildings", "track", "markings")
VIEWBOX = "-400 -470 1320 970"
EXPECTED_PNG_SIZE = (3960, 2910)
SVG_NS = "http://www.w3.org/2000/svg"

ET.register_namespace("", SVG_NS)


def fail(message: str) -> int:
    print(f"render_assets: error: {message}", file=sys.stderr)
    return 1


def local_name(tag: str) -> str:
    return tag.rsplit("}", 1)[-1]


def namespace_ids_and_refs(element: ET.Element, prefix: str) -> None:
    """Prefix IDs and same-document URL/fragment references below element."""

    for node in element.iter():
        if "id" in node.attrib:
            node.attrib["id"] = f"{prefix}-{node.attrib['id']}"
        for key, value in list(node.attrib.items()):
            if local_name(key) == "href" and value.startswith("#"):
                node.set(key, f"#{prefix}-{value[1:]}")
            elif "url(" in value:
                node.set(key, re.sub(r"""url\(\s*['"]?#([\w:.-]+)['"]?\s*\)""",
                                     rf"url(#{prefix}-\1)", value))


def merge_layers() -> Path:
    combined = ET.Element(
        f"{{{SVG_NS}}}svg",
        {
            "viewBox": VIEWBOX,
            "width": "1320",
            "height": "970",
            "role": "img",
            "aria-label": "Interlagos architectural site drawing",
        },
    )
    combined_defs = ET.SubElement(combined, f"{{{SVG_NS}}}defs")

    for layer in LAYERS:
        path = ASSETS / f"{layer}.svg"
        if not path.is_file():
            raise FileNotFoundError(f"missing SVG layer: {path.relative_to(ROOT)}")

        tree = ET.parse(path)
        source_root = tree.getroot()
        actual_viewbox = " ".join(source_root.attrib.get("viewBox", "").split())
        if actual_viewbox != VIEWBOX:
            raise ValueError(
                f"{layer}.svg viewBox is {actual_viewbox!r}, expected {VIEWBOX!r}"
            )

        namespace_ids_and_refs(source_root, f"pw-{layer}")
        group = ET.SubElement(
            combined,
            f"{{{SVG_NS}}}g",
            {"id": f"layer-{layer}", "data-layer": layer},
        )
        group.attrib.update({k: v for k, v in source_root.items()
                             if k not in ("id", "width", "height", "viewBox")})
        for child in source_root:
            if local_name(child.tag) == "defs":
                combined_defs.extend(child)
            else:
                group.append(child)

    output = ASSETS / "site.svg"
    ET.ElementTree(combined).write(output, encoding="utf-8", xml_declaration=True)
    return output


def png_size(path: Path) -> tuple[int, int]:
    with path.open("rb") as stream:
        header = stream.read(24)
    if len(header) < 24 or header[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"not a PNG file: {path}")
    return struct.unpack(">II", header[16:24])


def main() -> int:
    resvg = shutil.which("resvg")
    if resvg is None:
        return fail("resvg is not installed or not on PATH")

    try:
        svg_path = merge_layers()
        png_path = ASSETS / "site.png"
        subprocess.run(
            [resvg, "--width", "3960", str(svg_path), str(png_path)],
            check=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        size = png_size(png_path)
    except (FileNotFoundError, ET.ParseError, ValueError) as exc:
        return fail(str(exc))
    except subprocess.CalledProcessError as exc:
        detail = (exc.stderr or exc.stdout or "").strip()
        return fail("resvg failed" + (f": {detail}" if detail else ""))

    if size != EXPECTED_PNG_SIZE:
        return fail(
            f"rendered PNG is {size[0]}x{size[1]}, expected "
            f"{EXPECTED_PNG_SIZE[0]}x{EXPECTED_PNG_SIZE[1]}"
        )

    print(f"wrote {svg_path.relative_to(ROOT)}")
    print(f"wrote {png_path.relative_to(ROOT)} ({size[0]}x{size[1]})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
