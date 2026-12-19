#!/usr/bin/env python3
"""Generate runtime/lua/string_decode_sjis.lua and string_decode_ibm437.lua.

Usage: python3 gen_string_decode_tables.py <output-dir>
Source data: Python's built-in "shift_jis" and "cp437" codecs.
"""
import sys
from pathlib import Path

out = Path(sys.argv[1])
python_version = ".".join(str(part) for part in sys.version_info[:3])

# Shift_JIS: one row per lead byte, 188 four-digit hex code points (trail 0x40..0xFC).
rows = []
for lead in [*range(0x81, 0xA0), *range(0xE0, 0xFD)]:
    s = ""
    for trail in range(0x40, 0xFD):
        try:
            s += "%04X" % ord(bytes([lead, trail]).decode("shift_jis"))
        except (UnicodeDecodeError, TypeError):
            s += "0000"  # unmapped
    rows.append((lead, s))

(out / "string_decode_sjis.lua").write_text(
    "--\n-- Shift_JIS (JIS X 0208 + half-width katakana) to Unicode lookup data.\n--\n"
    "-- GENERATED from Python's \"shift_jis\" codec by gen_string_decode_tables.py.\n"
    f"-- Python version: {python_version}; do not edit by hand.\n--\n"
    "-- Single bytes: 0x00-0x7F -> ASCII, 0xA1-0xDF -> U+FF61..U+FF9F (half-width\n"
    "-- katakana; computed in string_decode.lua, not stored here).\n"
    "-- Double bytes: `rows[lead]` is a string of 188 four-digit hex code points,\n"
    "-- one per trail byte 0x40..0xFC; \"0000\" marks an unmapped trail byte.\n--\n\n"
    "local rows = {}\n"
    + "".join('rows[0x%02X] = "%s"\n' % r for r in rows)
    + "\nreturn rows\n")

# IBM437: code points for bytes 0x80..0xFF (0x00..0x7F are ASCII).
cp = [ord(bytes([b]).decode("cp437")) for b in range(0x80, 0x100)]
(out / "string_decode_ibm437.lua").write_text(
    "--\n-- IBM437 (DOS Latin US) to Unicode lookup data for bytes 0x80..0xFF.\n"
    "-- Bytes 0x00..0x7F are identical to ASCII.\n--\n"
    "-- GENERATED from Python's \"cp437\" codec by gen_string_decode_tables.py.\n"
    f"-- Python version: {python_version}; do not edit by hand.\n--\n\n"
    "return {\n"
    + "".join("    " + ", ".join("0x%04X" % c for c in cp[i:i + 8]) + ",\n" for i in range(0, 128, 8))
    + "}\n")
