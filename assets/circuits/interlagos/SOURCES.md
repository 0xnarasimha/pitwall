# Interlagos geometry and artwork

## Upstream source (pinned)

- Repository: <https://github.com/bacinger/f1-circuits>
- Revision: `fda4a2f74728fa033c81ba8d3b628966a4a095d2`
- GeoJSON: <https://raw.githubusercontent.com/bacinger/f1-circuits/fda4a2f74728fa033c81ba8d3b628966a4a095d2/circuits/br-1940.geojson>
  → stored verbatim as `source.geojson` in this directory.
- License: <https://raw.githubusercontent.com/bacinger/f1-circuits/fda4a2f74728fa033c81ba8d3b628966a4a095d2/LICENSE.md>
  → stored verbatim as `LICENSE.md` in this directory. MIT license,
  copyright © 2019-2025 Tomislav Bacinger; the notice in `LICENSE.md`
  is preserved unmodified, as the license requires.
- Acquisition date: 2026-12-16 (direct download of the two raw files
  at the pinned revision; no runtime download is used by the app).
- Git blob IDs (`git hash-object` of the untouched files, verified at
  acquisition):
  - `source.geojson`: `8a4c39663393646f983b4987ec71fecf7b26b1b0`
  - `LICENSE.md`: `0dea871a7a99f3a22b2d6c4e7dd0666f82956065`

## Source data notes

- One GeoJSON `LineString` (`br-1940`, Autódromo José Carlos Pace -
  Interlagos, São Paulo), 171 positions including the closing
  duplicate of the first position; no elevation at individual points.
- Metadata length: 4309 m (`properties.length`, recorded as
  `sourceLengthM` in `circuit.json`). This is the upstream figure,
  not the projected polyline length (see below).

## Coordinate conventions and projection

Input positions are `[lon, lat]` in degrees. Output `(x, y)` is in
local metres, +X right, +Y down, origin at the infield pivot. The
axes are deliberately **not** swapped after this transform: `x` comes
from latitude and `y` from longitude, which fixes the map orientation
used by all downstream artwork.

```text
x = 786 + (lat + 23.696978) × 111320
y = (lon + 46.700536) × 111320 × cos(23.7 × π / 180) − 318
```

Checks (enforced by `tests/test_geometry.py`): first projected point
≈ `(32.809, −253.681)`, second ≈ `(−194.395, −194.969)` (within
0.02 m); projected bounds ≈ `[−263.30, 786] × [−318, 344.86]`; raw
projected polyline length ≈ 4302.54 m (±1 m; a projection
approximation, not the official lap distance); the shoelace sum
`Σ(xᵢyᵢ₊₁ − xᵢ₊₁yᵢ)` is **negative** in these screen coordinates. A
reversed or mirrored input is rejected, never silently re-oriented.

## Derived files and regeneration

`tools/prepare_circuit.py` (Python standard library only) strips the
closing duplicate, rounds bends with quadratic-Bezier corner cuts
targeting 1 m departure (verified ≤ 2 m from the source polyline in
both directions), and samples 2048 positions at equal arc distances
over `[0, L)` with progress zero anchored at the source seam.
Heading is the cyclic central difference; the normal is
`(−sin θ, cos θ)`; curvature is the signed wrapped heading change
per metre; `speedMultiplier` ranges over `[0.72, 1]` by curvature
(cyclically smoothed) and `timeFraction` is the normalized
cumulative `distance / speed` integral.

To rebuild the artwork, install NumPy, ContourPy and `resvg`. Run these
commands from the repository root:

```sh
python3 tools/prepare_circuit.py     # geometry and review/M2-centerline.svg
python3 tools/validate_geometry.py
python3 tools/draw_facility.py       # terrain, infrastructure, buildings and guide
python3 tools/generate_track.py      # pavement and markings
python3 tools/render_assets.py       # merge layers and render site.png
```

Git tracks the input data, generation scripts and runtime files. The five
SVG layers, merged `site.svg` and diagnostic drawings in `review/` are
temporary. Change the scripts to preserve edits across rebuilds. The
launcher reads `centerline.json`, `annotations.json` and `site.png`.

## Guide and schematic placements

- Frozen production frame: `viewBox="-400 -470 1320 970"`, origin at the
  infield pivot `(0,0)`. All five production layers and the
  merged `site.svg` use this frame; the QML world item anchors local
  `(0,0)` at design pivot `(800,540)`.
- Guide: `review/M3-guide.svg`, generated from the
  derived centerline. It shows ±9 m and ±18 m offsets, equal-arc sample
  indices every 128, the start seam (progress 0), the pivot, and turn
  anchors at samples 149, 197, 285, 656, 746, 949, 1009, 1099, 1165,
  1303, 1398, 1533, 1604, 1720 and 1899 in lap order.
- Visual cross-check, 2026-12-16: [Formula 1 circuit map and stand notes](https://www.formula1.com/en/racing/2025/brazil/circuit)
  ([numbered overhead](https://media.formula1.com/image/upload/c_fit,h_704/q_auto/v1740000001/content/dam/fom-website/2018-redesign-assets/Circuit%20maps%2016x9/Brazil_Circuit.webp)).
  Sector splits near the end of Reta Oposta and before Junção are
  illustrative (591 and 1478), not timing coordinates. Names checked
  against [Interlagos Circuit – track description](https://en.wikipedia.org/wiki/Interlagos_Circuit).
- Pit/start straight: the seam lies on the top straight in this locked
  orientation; the pit zone is drawn on the infield side (negative stored
  normal, toward the pivot). The lane leaves near T15 and rejoins after
  T03. This is a schematic placement, not a surveyed footprint.
- Turn anchors are schematic: chosen from curvature clusters and the
  lap sequence of the derived geometry. They are labels for the drawing,
  not measurements. Building footprints, terrain lines and service roads
  are original illustrations derived from these anchors. The contours
  do not represent measured elevations.
