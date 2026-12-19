#!/usr/bin/env python3
"""Editable schematic master for the surroundings, in the circuit's metre frame.

Only needed to redraw the original three SVGs and guide. The regular build
composes the editable SVGs on disk and needs neither NumPy nor contourpy.
"""

from math import cos, degrees, pi, sin
from random import Random

import contourpy
import numpy as np

from generate_track import ASSETS, ROOT, TURNS, VIEWBOX, load_points, offset_point, path_from


POINTS = load_points()
HEAD = f'<svg xmlns="http://www.w3.org/2000/svg" width="1320" height="970" viewBox="{VIEWBOX}">'


def at(i, offset=0):
    return offset_point(POINTS[i % len(POINTS)], offset)


def arc(start, end, offset):
    return path_from([at(i, offset) for i in range(start, end + 1, 2)])


def on_track(i, offset):
    x, y = at(i, offset)
    return f'translate({x:.2f} {y:.2f}) rotate({degrees(POINTS[i]["heading"]):.2f})'


def ink(d, color, width=.55, dash="", fill="none"):
    pattern = f' stroke-dasharray="{dash}"' if dash else ""
    return f'<path d="{d}" stroke="#{color}" stroke-width="{width}" fill="{fill}"{pattern}/>'


def save(layer, parts):
    svg = [HEAD, '<g stroke-linejoin="round">', *parts, '</g>', '</svg>']
    (ASSETS / f"{layer}.svg").write_text("\n".join(svg) + "\n")


def guide():
    parts = [HEAD, '<g font-family="IBM Plex Mono"><rect x="-400" y="-470" width="1320" height="970" fill="#050505"/>']
    for offset in (-18, -9, 0, 9, 18):
        parts.append(ink(arc(0, 2048, offset)+" Z", "ddd" if not offset else "555", 1))
    parts.append(ink(arc(1940, 2158, -20), "bbb", 3))
    parts.append(ink("M-14 0H14 M0 -14V14", "fff", 1))
    for i in range(0, 2048, 128):
        x, y = at(i)
        tx, ty = at(i, 37)
        parts.append(ink(f"M{x} {y}L{tx} {ty}", "888"))
        parts.append(f'<text x="{tx}" y="{ty}" font-size="10" fill="#bbb">{i}</text>')
    for n, i in enumerate(TURNS, 1):
        x, y = at(i, -22)
        parts.append(f'<text x="{x}" y="{y}" font-size="12" fill="white" text-anchor="middle">T{n:02}</text>')
    parts += ['<text x="-360" y="-400" fill="white" font-size="16">Interlagos / 2048 samples · 0 start · ±9 / ±18 m · + pivot</text>', '</g></svg>']
    (ROOT / "review").mkdir(exist_ok=True)
    (ROOT / "review/M3-guide.svg").write_text("\n".join(parts))


def terrain():
    # Contours of one continuous illustrative field, never elevation data.
    x, y = np.meshgrid(np.arange(-400, 921, 4), np.arange(-470, 501, 4))
    field = .17*x + .06*y + 7*np.sin((x-2*y)/52) + 2*np.cos((x+3*y)/34)
    for u, v, rx, ry, high in [
        (-255, -317, 178, 190, 133), (-283, 220, 140, 150, 157),
        (72, 98, 213, 137, -94), (238, -274, 189, 154, 77),
        (405, 207, 123, 102, 82), (650, -34, 142, 138, -115),
        (822, 318, 183, 107, 126), (231, 446, 254, 76, -104),
    ]:
        field += high*np.exp(-((x-u)/rx)**2-((y-v)/ry)**2)
    lines = contourpy.contour_generator(x=x, y=y, z=field)
    parts = ['''<defs>
    <linearGradient id="west"><stop stop-color="white" stop-opacity="0"/>
    <stop offset=".095" stop-color="white"/></linearGradient>
    <mask id="margin"><rect x="-400" y="-470" width="1320" height="970" fill="url(#west)"/></mask>
    </defs><g id="contours" mask="url(#margin)">''']
    for level in range(-220, 300, 8):
        for contour in lines.lines(level):
            if len(contour) > 8:
                major = level % 40 == 0
                parts.append(ink(path_from(contour.tolist()), "343434" if major else "252525", .64 if major else .49))
    parts.append('</g><g id="parcels">')
    for path in [
        "M-360 -122L-348 -267L-300 -352L-67 -409L-51 -352M-348 -267L-288 -265L-260 -332L-17 -392",
        "M-337 74L-315 189L-274 241L-56 310L33 372L176 407L157 481M-274 241L-315 284L-255 313L-235 292L-126 322",
        "M145 394L338 442L389 419L498 440L641 387L727 300L798 277L882 161",
        "M685 366L672 314L746 248L818 225L880 80L823 53M718 -334L834 -235L881 -111",
        "M-120 -102L-117 -70L-159 4L-165 58L-103 117L77 167L165 125L203 51",
        "M210 205L292 178L340 206L395 185L393 138M380 217L457 245L437 285L373 271Z",
        "M564 -49L638 -91L701 -78L737 -12L712 51L633 11L577 12Z",
    ]:
        parts.append(ink(path, "373737", .68))
    # Survey symbols for wooded parcel edges; keep the interior clearing quiet.
    rng = Random(32)
    parts.append('</g><g id="groves">')
    for x, y, rx, ry, count in [(-225, 207, 64, 23, 54), (-287, -32, 19, 34, 28),
                                (181, 131, 48, 30, 36), (411, 212, 36, 17, 28),
                                (603, -24, 36, 21, 31), (637, 233, 52, 22, 43),
                                (727, -276, 45, 16, 35), (-248, -373, 30, 12, 20)]:
        for _ in range(count):
            angle, radius = rng.uniform(0, 6.28), rng.random()**.5
            u, v = x + rx*cos(angle)*radius, y + ry*sin(angle)*radius
            r = rng.uniform(2, 6)
            parts.append(f'<circle cx="{u:.1f}" cy="{v:.1f}" r="{r:.1f}" stroke="#383838" fill="#101010" stroke-width=".45"/>')
            parts.append(ink(f"M{u:.1f} {v-1:.1f}v2m-1 -1h2", "484848", .45))
    save("terrain", parts + ['</g>'])


def road(d, width, center=True):
    return [ink(d, "555", width+.95), ink(d, "111", width),
            ink(d, "494949", .48, "5 4") if center else ""]


def infrastructure():
    parts = ['<g id="access">']
    for d, w in [
        ("M-326 16C-332 -209 -356 -264 -182 -308L198 -403Q341 -442 489 -395L736 -330L915 -236", 11),
        ("M-326 16C-328 196 -186 243 -45 278L391 390C557 436 617 340 690 246Q867 178 850 -18Q846 -221 665 -316L493 -359Q442 -368 427 -410", 9),
        ("M-101 -329L-120 -287Q-128 -272 -148 -266L-253 -237Q-309 -221 -306 -163", 6),
        ("M120 -314L106 -342Q101 -357 122 -363L312 -409", 5),
        ("M-193 -93Q-13 -114 139 -173Q158 -183 157 -146L143 -99Q145 -66 203 -25L412 127Q502 187 456 260L435 284Q422 296 397 289L-114 155C-188 135 -223 69 -206 16L-173 -54", 7),
        ("M-129 -146L-104 -115M63 -149L77 -185M146 -106L178 -88M176 -45L137 66Q129 108 97 123L-4 170Q-10 175 -2 189", 5),
        ("M-177 109L-110 109L55 151L74 203M139 62Q189 42 247 55L385 154Q412 172 387 188L322 222L319 268", 5),
        ("M660 285Q540 323 564 191L599 149Q603 137 584 125L505 75Q462 49 465 -18L482 -85Q484 -106 458 -88L386 -39Q371 -31 349 -50L247 -120Q221 -142 242 -177L261 -202Q284 -222 314 -213L328 -201", 6),
        ("M561 -83L604 -115Q658 -158 692 -129Q730 -102 741 -19Q747 38 712 73Q702 80 684 70L580 11Q545 -12 561 -83Z", 5),
        ("M665 260L716 205L790 172M842 -116L875 -117M548 381L591 433", 5),
    ]:
        parts.extend(road(d, w))
    parts.append('</g><g id="barriers">')
    # Intermittent breaks at the ends of each section are marshal openings.
    for start, end in [(14, 98), (104, 169), (174, 228), (232, 350),
                       (357, 545), (550, 681), (688, 785), (790, 922), (927, 1026),
                       (1032, 1121), (1125, 1210), (1215, 1328), (1334, 1436),
                       (1440, 1547), (1555, 1696), (1700, 1820), (1826, 2006), (2011, 2056)]:
        for side in (-1, 1):
            if side == -1 and (start < 228 or start >= 1826):
                continue
            parts.append(ink(arc(start, end, 16.2*side), "737373", .68))
            parts.append(ink(arc(start, end, 17.7*side), "515151", .54))
            parts.append(ink(arc(start, end, 19*side), "686868", 1.35, ".55 4.5"))
            if start not in (1032, 1215):
                parts.append(ink(arc(start, end, 21*side), "454545", .5, "6 2"))
    parts.append('</g><g id="gravel">')
    for start, end, side, depth in [(120,189,1,29), (246,339,1,26), (624,696,1,36),
                                    (719,782,1,23), (930,979,-1,19), (1136,1194,1,22),
                                    (1270,1330,-1,15), (1364,1444,1,16), (1507,1566,1,33),
                                    (1694,1760,1,20)]:
        def limit(i):
            return side*(14+depth*sin((i-start)/(end-start)*pi)**.8)
        outer = [at(i, limit(i)) for i in range(start, end+1)]
        inner = [at(i, 13*side) for i in range(end, start-1, -1)]
        parts.append(ink(path_from(outer+inner, True), "595959", .7, fill="#131313"))
        for i in range(start+1, end-3, 2):
            parts.append(ink(path_from([at(i, 14*side), at(i+3, limit(i+3))]), "535353", .57))
        parts.append(ink(path_from(outer), "888", 1.35, "3 1"))
    parts.append('</g><g id="pit-lane">')
    lane = ("M448 -298C370 -289 319 -304 224 -279L-156 -184"
            "Q-224 -167 -202 -130C-155 -71 -182 -39 -193 2"
            "Q-223 121 -129 164Q-80 187 -4 223")
    parts += road(lane, 9)
    parts.append(ink(lane, "929292", .78, "7 4"))
    parts += road("M-188 -157L-164 -144Q-151 -139 -124 -145L138 -212Q164 -220 155 -239L145 -258", 6)
    parts.append(f'<g transform="{on_track(20, -12)}">')
    for i in range(-165, 162, 21):
        parts.append(ink(f"M{i} 0h18m-18 1.7h18", "bababa", .9))
    parts.append('</g></g><g id="drains">')
    for i0, i1, side in [(255, 332, 1), (366, 628, -1), (803, 910, -1), (1440, 1515, 1),
                         (1568, 1664, 1), (1740, 1870, 1)]:
        parts.append(ink(arc(i0, i1, side*25), "656565", 1.65, ".6 1.3"))
        parts.append(ink(arc(i0, i1, side*26), "555", .55))
    save("infrastructure", parts + ['</g>'])


def buildings():
    parts = [f'<g id="garages" transform="{on_track(20, -42)}">',
             ink("M-140 -14H140V14H-140Z", "bbb", .95, fill="#131313"),
             ink("M-140 -11H140M-140 10H140M-140 -5H140M-140 7H140", "8e8e8e", .62)]
    for x in range(-140, 140, 10):
        parts.extend([f'<g transform="translate({x} 0)">',
                      ink("M0 -14V14M1 14V-14M1 -11L10 7M1 7L10 -11", "777", .53),
                      ink("M2 11h6v2H2Z M2 -13h6v1H2Z", "aaa", .68),
                      ink("M2 15v3h6v-3", "777", .6),
                      ink("M2 -14v-4h6v4M3 -17h4", "696969", .65), '</g>'])
    parts.append(ink("M-140 -3H140V1H-140Z", "aaa", .69, fill="#363636"))
    parts.append(ink("M-139 -1H139", "aaa", 2.8, "1 2"))
    parts.append('</g><g id="stands">')
    for i, offset, bays, depth in [(46, 35, 11, 21), (1990, 33, 8, 19), (1924, 34, 5, 18),
                                    (508, 39, 10, 21), (392, 37, 6, 15), (834, -39, 6, 17),
                                    (887, -39, 4, 17), (1480, -33, 4, 13), (1639, 38, 5, 17)]:
        parts.append(f'<g transform="{on_track(i, offset)} translate({-bays*9} {-depth/2})">')
        for j in range(bays):
            parts.append(f'<g transform="translate({j*18} 0)">')
            parts.append(ink(f"M0 0h18v{depth}H0Z", "959595", .81, fill="#101010"))
            for row in range(2, depth-1, 2):
                parts.append(ink(f"M.5 {row}h14", "737373", .58))
            parts.append(ink(f"M14 0v{depth}M17.5 0v{depth}M.3 1L7 4L14 1", "909090", .52))
            parts.append(ink(f"M15.7 1v{depth-2}", "a8a8a8", 2.8, ".5 1"))
            parts.append(ink(f"M3 {depth}v3h5v-3M4 {depth+1.5}h3", "666", .56))
            parts.append('</g>')
        parts.append('</g>')
    parts.append('</g><g id="paddock">')
    for x, y, angle, count, w, h in [
        (-138,-132,-14,8,13,12), (-24,-161,-14,10,13,12),
        (-147,-299,-14,7,12,23), (-37,-326,-14,6,14,20), (96,-365,-14,3,15,21),
        (-239,-273,-14,4,15,15), (-200,-319,-14,4,12,7),
        (-166,76,19,4,14,10), (305,156,36,3,13,12),
        (431,186,34,3,9,16), (572,-72,-22,5,11,15),
        (594,176,-32,4,13,15), (603,192,-32,4,13,9),
        (312,-144,46,3,9,15), (127,344,14,8,15,20), (36,322,14,5,14,12),
    ]:
        parts.append(f'<g transform="translate({x} {y}) rotate({angle})">')
        for j in range(count):
            parts.append(f'<g transform="translate({(w+1)*j} 0)">')
            parts.append(ink(f"M0 0h{w}v{h}H0Z", "707070", .65, fill="#111"))
            parts.append(ink(f"M0 {h/2}h{w}M0 0L{w/2} {h/2}L{w} 0M0 {h}L{w/2} {h/2}L{w} {h}", "494949", .55))
            parts.append(ink(f"M2 0v-2h4v2M2 {h+2}h{w-4}", "757575", .6))
            parts.append('</g>')
        parts.append('</g>')
    parts.append('</g><g id="aprons">')
    for x, y, angle, bays in [(-205,-366,-14,31), (-56,-397,-14,23), (-135,119,14,15),
                               (24,162,14,17), (262,225,14,23), (591,-59,-23,16),
                               (625,208,-33,18), (422,234,20,9), (270,-133,35,8)]:
        parts.append(f'<g transform="translate({x} {y}) rotate({angle})">')
        for j in range(bays):
            parts.append(ink(f"M{j*4} 0v7m0 6v7", "565656", .52))
        parts.append(ink(f"M0 0h{(bays-1)*4}M0 20h{(bays-1)*4}", "686868"))
        parts.append('</g>')
    save("buildings", parts+['</g>'])


if __name__ == "__main__":
    guide()
    terrain()
    infrastructure()
    buildings()
