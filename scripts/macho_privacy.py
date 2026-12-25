# SPDX-License-Identifier: GPL-3.0-only
"""Verify Apple strip -S against the thin executable layout used by ScribWave."""

import hashlib
import re
import shutil
import struct
import subprocess
import tempfile
from pathlib import Path

MAIN_EXECUTABLE = "Contents/MacOS/ScribWave"
LOCAL_PATH = re.compile(rb"/Users/|/home/|/(?:private/)?(?:var/folders|var/tmp|tmp)/")
PUBLIC_PATHS = {
    MAIN_EXECUTABLE: (
        b"/Users/runner/.cargo/registry/src/index.crates.io-1949cf8c6b5b557f/lazy_static-1.5.0/src/",
    ),
    "Contents/Frameworks/llama.framework/Versions/A/llama": (
        b"/Users/runner/work/llama.cpp/llama.cpp/ggml/",
        b"/Users/runner/work/llama.cpp/llama.cpp/src/",
        b"/Users/runner/work/llama.cpp/llama.cpp/tools/",
        b"/tmp/perf-metal-%d.gputrace",
    ),
}

SEGMENT_64 = 0x19
SYMTAB = 0x02
DYSYMTAB = 0x0B
CODE_SIGNATURE = 0x1D


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def check_private_paths(app, *, staged_executable=None):
    """Count known public dependency paths and reject any other local path."""
    known = 0
    for path in app.rglob("*"):
        relative = path.relative_to(app).as_posix()
        if path.is_symlink():
            payload = str(path.readlink()).encode()
        elif path.is_file():
            if relative == MAIN_EXECUTABLE and staged_executable is not None:
                path = staged_executable
            payload = path.read_bytes()
        else:
            continue
        for match in LOCAL_PATH.finditer(payload):
            if not any(payload.startswith(prefix, match.start()) for prefix in PUBLIC_PATHS.get(relative, ())):
                raise ValueError("local developer path in packaged payload")
            known += 1
    return known


def _parse_executable(data):
    """Separate mapped bytes and runtime metadata from the debug and signature tables."""
    try:
        magic, cpu, _, file_type, count, command_size, _, _ = struct.unpack_from("<8I", data)
        if magic != 0xFEEDFACF or cpu not in (0x0100000C, 0x01000007) or file_type != 2:
            raise ValueError("expected a thin 64-bit Mach-O executable")
        end = 32 + command_size
        offset = 32
        commands = []
        tables = {}
        linkedit = None
        for _ in range(count):
            kind, size = struct.unpack_from("<II", data, offset)
            if size < 8 or size % 8 or offset + size > end or offset + size > len(data):
                raise ValueError("invalid Mach-O load command size")
            command = data[offset:offset + size]
            offset += size
            if kind == SEGMENT_64:
                name, _, _, fileoff, filesize = struct.unpack_from("<16s4Q", command, 8)
                if name.rstrip(b"\0") == b"__LINKEDIT":
                    if linkedit is not None or fileoff + filesize != len(data) or fileoff < end:
                        raise ValueError("unexpected __LINKEDIT layout")
                    linkedit = fileoff
                    command = command[:32] + bytes(8) + command[40:48] + bytes(8) + command[56:]
                elif filesize and fileoff + filesize > len(data):
                    raise ValueError("invalid file-backed Mach-O segment")
            elif kind in (SYMTAB, DYSYMTAB, CODE_SIGNATURE):
                if kind in tables:
                    raise ValueError("duplicate Mach-O table")
                field_count = {SYMTAB: 4, DYSYMTAB: 18, CODE_SIGNATURE: 2}[kind]
                fields = struct.unpack("<" + "I" * field_count, command[8:])
                tables[kind] = fields
                keep = {SYMTAB: (0,), DYSYMTAB: (0, 3, 5, 13), CODE_SIGNATURE: ()}[kind]
                command = (kind, size, tuple(fields[index] for index in keep))
            commands.append(command)

        if offset != end or linkedit is None:
            raise ValueError("incomplete Mach-O layout")
        symoff, nsyms, stroff, strsize = tables[SYMTAB]
        (ilocalsym, nlocalsym, iextdefsym, nextdefsym, iundefsym, nundefsym,
         tocoff, ntoc, modtaboff, nmodtab, extrefsymoff, nextrefsyms,
         indirectoff, nindirect, extreloff, nextrel, locreloff, nlocrel) = tables[DYSYMTAB]
        sigoff, sigsize = tables.get(CODE_SIGNATURE, (len(data), 0))
        indirect_end = indirectoff + nindirect * 4
        strings_end = stroff + strsize
        if (any((tocoff, ntoc, modtaboff, nmodtab, extrefsymoff, nextrefsyms,
                 extreloff, nextrel, locreloff, nlocrel))
                or ilocalsym != 0 or iextdefsym != nlocalsym
                or iundefsym != iextdefsym + nextdefsym or nsyms != iundefsym + nundefsym
                or not (linkedit <= symoff and symoff + nsyms * 16 == indirectoff
                        and 0 <= stroff - indirect_end < 16
                        and 0 <= sigoff - strings_end < 16 and sigoff + sigsize == len(data))
                or any(data[indirect_end:stroff]) or any(data[strings_end:sigoff])):
            raise ValueError("unsupported Mach-O symbol or signature layout")

        symbols = []
        for strx, kind, section, description, value in struct.iter_unpack("<IBBHQ", data[symoff:indirectoff]):
            start = stroff + strx
            stop = data.find(b"\0", start, strings_end)
            if stop < 0:
                raise ValueError("out-of-bounds Mach-O symbol name")
            symbols.append((data[start:stop], kind, section, description, value))
        external = symbols[iextdefsym:]
        if any(symbol[1] & 0xE0 for symbol in external):
            raise ValueError("unexpected debug entry in external symbols")

        indirect = []
        for (index,) in struct.iter_unpack("<I", data[indirectoff:indirect_end]):
            if index in (0x40000000, 0x80000000, 0xC0000000):
                indirect.append(index)
            elif index >= nsyms or symbols[index][1] & 0xE0:
                raise ValueError("invalid runtime indirect symbol index")
            else:
                indirect.append(symbols[index])
        retained = [symbol for symbol in symbols if not symbol[1] & 0xE0]
        return data[:32], commands, data[end:symoff], retained, indirect, len(symbols) - len(retained)
    except (KeyError, struct.error) as exc:
        raise ValueError("incomplete or invalid Mach-O tables") from exc


def verify_strip(original, stripped):
    original_parts = _parse_executable(original)
    stripped_parts = _parse_executable(stripped)
    if original_parts[:-1] != stripped_parts[:-1] or stripped_parts[-1] != 0:
        raise ValueError("strip changed Mach-O runtime bytes, load commands or retained symbols")
    return {
        "method": "apple-strip-S",
        "originalExecutableSHA256": sha256(original),
        "strippedExecutableSHA256": sha256(stripped),
        "unchangedMappedBytesSHA256": sha256(original_parts[2]),
        "removedDebugSymbols": original_parts[-1],
    }


def sanitize_release(app):
    """Strip and verify an isolated copy before replacing the staged executable."""
    executable = app / MAIN_EXECUTABLE
    if (app.is_symlink() or any(path.is_symlink() for path in (executable, executable.parent, executable.parent.parent))
            or not executable.is_file()):
        raise ValueError("expected an executable inside the staged app")
    with tempfile.TemporaryDirectory(dir=app.parent) as temporary:
        copy = Path(temporary) / executable.name
        shutil.copy2(executable, copy)
        subprocess.run(["/usr/bin/xcrun", "strip", "-S", str(copy)], check=True, capture_output=True)
        result = verify_strip(executable.read_bytes(), copy.read_bytes())
        result["knownPublicPathOccurrences"] = check_private_paths(app, staged_executable=copy)
        copy.replace(executable)
    return result
