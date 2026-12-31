"""Make a single-architecture Godot export template from the official ZIP."""

import argparse
import struct
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

CPU_TYPES = {"arm64": 0x0100000C, "x86_64": 0x01000007}


def extract_slice(binary: bytes, architecture: str) -> bytes:
    magic, count = struct.unpack_from(">II", binary)
    if magic != 0xCAFEBABE:
        raise ValueError("Expected the official 32-bit fat Mach-O header")
    entries = binary[8 : 8 + count * 20]
    for cpu, _, offset, size, _ in struct.iter_unpack(">IIIII", entries):
        if cpu == CPU_TYPES[architecture] and size and offset + size <= len(binary):
            return binary[offset : offset + size]
    raise ValueError(f"No valid {architecture} slice in the Godot template")


def create_template(template: Path, architecture: str) -> None:
    staged = template.with_suffix(".tmp")
    with ZipFile(template) as source, ZipFile(staged, "w", ZIP_DEFLATED) as destination:
        for member in source.infolist():
            data = source.read(member)
            if member.filename.endswith(("/godot_macos_debug.universal", "/godot_macos_release.universal")):
                member.filename = member.filename.removesuffix("universal") + architecture
                data = extract_slice(data, architecture)
            destination.writestr(member, data)
    staged.replace(template)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("template", type=Path)
    parser.add_argument("architecture", choices=CPU_TYPES)
    options = parser.parse_args()
    create_template(options.template, options.architecture)
