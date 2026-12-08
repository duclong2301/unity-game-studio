#!/usr/bin/env python3
"""WCAG 2.1 contrast ratio between two colours (standard library only).

Usage:
    python3 .claude/scripts/contrast.py '#FFFFFF' '#8FC9FF'
    python3 .claude/scripts/contrast.py FFF 0A0A0A

Prints the ratio and whether it passes the thresholds used by
.claude/docs/ui-audit.md: 4.5:1 normal text, 3:1 large text / UI parts.
Exit code 0 = passes 4.5:1, 1 = below 4.5:1, 2 = bad input.
"""
import sys


def parse(value):
    v = value.strip().lstrip("#")
    if len(v) == 3:
        v = "".join(c * 2 for c in v)
    if len(v) != 6:
        raise ValueError(value)
    return tuple(int(v[i:i + 2], 16) / 255 for i in (0, 2, 4))


def luminance(rgb):
    def chan(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (chan(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def main():
    if len(sys.argv) != 3:
        print(__doc__.strip().split("\n\n")[1], file=sys.stderr)
        return 2
    try:
        a, b = parse(sys.argv[1]), parse(sys.argv[2])
    except ValueError as e:
        print(f"bad colour: {e}", file=sys.stderr)
        return 2
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    ratio = (la + 0.05) / (lb + 0.05)
    normal = "PASS" if ratio >= 4.5 else "FAIL"
    large = "PASS" if ratio >= 3.0 else "FAIL"
    print(f"{ratio:.2f}:1  normal text {normal} (4.5:1) · large text / UI {large} (3:1)")
    return 0 if ratio >= 4.5 else 1


if __name__ == "__main__":
    sys.exit(main())
