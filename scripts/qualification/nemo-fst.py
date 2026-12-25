#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Inspect the pinned NeMo FSTs and compare a candidate grammar export."""

import argparse
import gzip
import hashlib
import json
import struct
import sys
import tarfile
import zipfile
import zlib
from importlib.metadata import PackageNotFoundError, version
from pathlib import Path


LANGUAGES = ("de", "en", "es", "fr", "hi", "it", "ja", "zh")
POSTPROCESS = {"en", "hi"}
FST_MAGIC = 2_125_659_606


def grammars(language):
    entries = ("classify", "verbalize")
    return entries + ("postprocess",) if language in POSTPROCESS else entries


def openfst_header(data):
    if struct.unpack_from("<i", data)[0] != FST_MAGIC:
        raise ValueError("Missing OpenFst magic number")
    offset = 4
    names = []
    for _ in range(2):
        length = struct.unpack_from("<i", data, offset)[0]
        if not 1 <= length <= 64:
            raise ValueError("Invalid OpenFst type name")
        offset += 4
        names.append(data[offset : offset + length].decode("ascii"))
        offset += length
    file_version, flags, _, start, states, _ = struct.unpack_from("<IIQqqq", data, offset)
    return {
        "fstType": names[0],
        "arcType": names[1],
        "version": file_version,
        "flags": flags,
        "start": start,
        "states": states,
    }


def audit(archive_path, languages, candidate=None, app_zip=None):
    executable = None
    if app_zip is not None:
        with zipfile.ZipFile(app_zip) as package:
            executable = package.read("ScribWave.app/Contents/MacOS/ScribWave")
    paths = {f"grammars/{lang}/{name}.fst.gz" for lang in languages for name in grammars(lang)}
    entries = {}
    with tarfile.open(archive_path, "r:gz") as archive:
        for member in archive:
            name = member.name.partition("/")[2]
            if name not in paths:
                continue
            if not member.isfile() or name in entries:
                raise ValueError(f"Ambiguous archive member {name}")
            compressed = archive.extractfile(member).read()
            if compressed[:3] != b"\x1f\x8b\x08" or compressed[3] not in (0, 8):
                raise ValueError(f"Unexpected gzip header for {name}")
            payload_start = compressed.index(b"\0", 10) + 1 if compressed[3] == 8 else 10
            raw = gzip.decompress(compressed)
            crc, size = struct.unpack_from("<II", compressed, len(compressed) - 8)
            if (zlib.crc32(raw), len(raw)) != (crc, size):
                raise ValueError(f"Invalid gzip trailer for {name}")
            compressor = zlib.compressobj(6, wbits=-15)
            deflated = compressor.compress(raw) + compressor.flush()
            record = {
                "gzipSHA256": hashlib.sha256(compressed).hexdigest(),
                "openFstSHA256": hashlib.sha256(raw).hexdigest(),
                "gzipCRC32": f"{crc:08x}",
                "rawBytes": size,
                "recompressedExactly": compressed[:payload_start] + deflated + compressed[-8:] == compressed,
                "openFstHeader": openfst_header(raw),
            }
            if executable is not None:
                record["inScribWaveExecutable"] = compressed in executable
            if candidate is not None:
                generated = candidate / Path(name.removesuffix(".gz")).relative_to("grammars")
                record["candidateMatches"] = generated.is_file() and generated.read_bytes() == raw
            entries[name] = record
    if paths - entries.keys():
        raise ValueError(f"Missing reference grammars: {', '.join(sorted(paths - entries.keys()))}")
    print(json.dumps({"zlibVersion": zlib.ZLIB_RUNTIME_VERSION, "grammars": entries}, indent=2, sort_keys=True))
    keys = ("recompressedExactly", "inScribWaveExecutable", "candidateMatches")
    return 0 if all(all(record.get(key, True) for key in keys) for record in entries.values()) else 1


def export_candidate(source, language, input_case, output):
    try:
        installed = version("pynini")
    except PackageNotFoundError:
        installed = None
    if installed != "2.1.6.post1":
        raise ValueError("Use Pynini 2.1.6.post1 in the grammar build environment")
    sys.path.insert(0, str(source.resolve(strict=True)))
    from nemo_text_processing.text_normalization.normalize import Normalizer

    normalizer = Normalizer(
        input_case=input_case,
        lang=language,
        deterministic=True,
        cache_dir=None,
        whitelist=None,
        post_process=language in POSTPROCESS,
    )
    transducers = {"classify": normalizer.tagger.fst, "verbalize": normalizer.verbalizer.fst}
    if language in POSTPROCESS:
        transducers["postprocess"] = normalizer.post_processor.fst
    directory = output / language
    directory.mkdir(parents=True, exist_ok=False)
    for name, fst in transducers.items():
        fst.write(str(directory / f"{name}.fst"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    verify = commands.add_parser("verify", help="validate the archived reference and compare optional outputs")
    verify.add_argument("reference", type=Path, help="pinned text-processing-rs tar.gz")
    verify.add_argument("--language", choices=LANGUAGES)
    verify.add_argument("--candidate", type=Path, help="directory of raw FSTs grouped by language")
    verify.add_argument("--app-zip", type=Path, help="ScribWave debug package verified before this check")
    export = commands.add_parser("export-candidate", help="try a direct export from pinned NVIDIA sources")
    export.add_argument("source", type=Path, help="extracted NVIDIA NeMo-text-processing tree")
    export.add_argument("output", type=Path)
    export.add_argument("--language", choices=LANGUAGES, required=True)
    export.add_argument("--input-case", choices=("cased", "lower_cased"), required=True)
    args = parser.parse_args()
    try:
        if args.command == "verify":
            languages = (args.language,) if args.language else LANGUAGES
            return audit(args.reference, languages, args.candidate, args.app_zip)
        export_candidate(args.source, args.language, args.input_case, args.output)
    except (OSError, ValueError, struct.error, tarfile.TarError, zipfile.BadZipFile) as error:
        parser.exit(2, f"{error}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
