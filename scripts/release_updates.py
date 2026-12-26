# SPDX-License-Identifier: GPL-3.0-only
"""Verify ScribWave's first signed Sparkle channel without private keys or network access."""

import argparse
import base64
import hashlib
import json
import plistlib
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import quote

import packaging

ROOT = packaging.ROOT
BUNDLE_ID = "fr.blancconseil.scribwave"
PROFILE = ROOT / "Resources/ReleaseUpdates.plist"
REPO_URL = "https://github.com/Romain04240/ScribWave"
FEED_URL = "https://raw.githubusercontent.com/Romain04240/ScribWave/main/updates/beta/appcast.xml"
SPARKLE = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
ATOM = "{http://www.w3.org/2005/Atom}"
FOOTER = re.compile(rb"<!-- sparkle-signatures:\nedSignature: ([A-Za-z0-9+/=]+)\nlength: ([0-9]+)\n-->\n\Z")
POLICY = {
    "SUAutomaticallyUpdate": False,
    "SUAllowsAutomaticUpdates": False,
    "SUAllowsPackageUpdates": False,
    "SUEnableSystemProfiling": False,
    "SUVerifyUpdateBeforeExtraction": True,
    "SURequireSignedFeed": True,
    "SURequireFeedBundleIdentifier": True,
    "SUSignedFeedFailureExpirationInterval": 0,
}


class UpdateError(ValueError):
    pass


def b64(value, size):
    try:
        data = base64.b64decode(value, validate=True)
    except (ValueError, TypeError):
        raise UpdateError("Invalid Ed25519 key or signature encoding.") from None
    if len(data) != size or base64.b64encode(data).decode() != value:
        raise UpdateError("Invalid Ed25519 key or signature length or encoding.")
    return data


def read_profile():
    profile = plistlib.loads(PROFILE.read_bytes())
    if set(profile) != {"SUFeedURL", "SUPublicEDKey"} or profile["SUFeedURL"] != FEED_URL:
        raise UpdateError("The release profile must use the exact ScribWave beta channel.")
    b64(profile["SUPublicEDKey"], 32)
    return profile


def verify_signature(public_key, signature, data_file):
    # RFC 8410 SubjectPublicKeyInfo for an Ed25519 public key. OpenSSL does the verification.
    with tempfile.TemporaryDirectory(prefix="scribwave-verify-") as tmp:
        key_file = Path(tmp) / "public.der"
        sig_file = Path(tmp) / "signature"
        key_file.write_bytes(bytes.fromhex("302a300506032b6570032100") + public_key)
        sig_file.write_bytes(signature)
        try:
            result = subprocess.run(
                ["openssl", "pkeyutl", "-verify", "-pubin", "-keyform", "DER", "-rawin",
                 "-inkey", str(key_file), "-sigfile", str(sig_file), "-in", str(data_file.resolve())],
                capture_output=True, timeout=60,
            )
        except (OSError, subprocess.TimeoutExpired):
            raise UpdateError("OpenSSL 3 or newer is required for offline Ed25519 verification.") from None
    if result.returncode:
        raise UpdateError("Ed25519 verification failed. Check the signature and use OpenSSL 3 or newer.")


def verify_channel(feed_file, profile, *, archive=None, tag=None):
    if feed_file.is_symlink() or not feed_file.is_file() or feed_file.stat().st_size > 1024 * 1024:
        raise UpdateError("Use a regular signed appcast file up to 1 MiB.")
    signed = feed_file.read_bytes()
    footer = FOOTER.search(signed)
    if footer is None or footer[2] != str(footer.start()).encode():
        raise UpdateError("The appcast lacks a valid Sparkle signature footer.")
    body = signed[:footer.start()]
    key = b64(profile["SUPublicEDKey"], 32)
    signature = b64(footer[1].decode(), 64)
    with tempfile.TemporaryDirectory(prefix="scribwave-appcast-") as tmp:
        body_file = Path(tmp) / "appcast.xml"
        body_file.write_bytes(body)
        verify_signature(key, signature, body_file)

    try:
        xml = body.decode("utf-8")
        if "<!DOCTYPE" in xml:
            raise UpdateError("The appcast cannot contain a DTD.")
        root = ET.fromstring(xml)
    except (UnicodeDecodeError, ET.ParseError):
        raise UpdateError("The signed appcast is not valid UTF-8 XML.") from None
    channels = root.findall("channel")
    if root.tag != "rss" or len(channels) != 1:
        raise UpdateError("Expected a single RSS channel.")
    channel = channels[0]
    identifiers = channel.findall(f"{SPARKLE}bundleIdentifier")
    self_links = [node.get("href") for node in channel.findall(f"{ATOM}link") if node.get("rel") == "self"]
    if (len(identifiers) != 1 or identifiers[0].text != BUNDLE_ID
            or self_links != [profile["SUFeedURL"]]):
        raise UpdateError("The signed appcast does not identify the exact bundle and channel.")
    proof = {
        "bundleIdentifier": BUNDLE_ID,
        "feedURL": profile["SUFeedURL"],
        "publicKeySHA256": hashlib.sha256(key).hexdigest(),
        "signedChannelSHA256": hashlib.sha256(signed).hexdigest(),
    }
    items = channel.findall("item")
    if archive is None:
        if items:
            raise UpdateError("The initial channel proof must be empty of update offers.")
    else:
        check_first_offer(items, archive, tag, key)
        proof["archiveSHA256"] = packaging.digest(archive)
        proof["tag"] = tag
    return proof


def check_first_offer(items, archive, tag, key):
    version = (ROOT / "VERSION").read_text().strip()
    build = plistlib.loads((ROOT / "Resources/Info.plist").read_bytes())["CFBundleVersion"]
    beta_tag = re.escape(f"v{version}-beta.") + r"[1-9][0-9]*(?:-build" + re.escape(str(build)) + r")?"
    # Keep the inherited BetterWispr tags intact, including its v0.1.0.
    if tag != f"scribwave-v{version}" and not re.fullmatch(beta_tag, tag or ""):
        raise UpdateError("Use the exact ScribWave release tag for this version.")
    if archive.is_symlink() or not archive.is_file() or archive.suffix != ".zip":
        raise UpdateError("Use the final notarized ZIP as a regular file.")
    enclosures = items[0].findall("enclosure") if len(items) == 1 else []
    if len(enclosures) != 1:
        raise UpdateError("The first published feed must contain a single update ZIP.")
    item = items[0]
    enclosure = enclosures[0]
    expected_url = f"{REPO_URL}/releases/download/{tag}/{quote(archive.name)}"
    for field, expected in (("version", build), ("shortVersionString", version)):
        element = item.findtext(f"{SPARKLE}{field}")
        attribute = enclosure.get(f"{SPARKLE}{field}")
        supplied = [value for value in (element, attribute) if value is not None]
        if not supplied or any(value != expected for value in supplied):
            raise UpdateError("The first appcast item must match the release version and build.")
    if (enclosure.get("url") != expected_url or enclosure.get("length") != str(archive.stat().st_size)
            or enclosure.get(f"{SPARKLE}installationType") not in (None, "application")
            or item.find(f"{SPARKLE}deltas") is not None or item.find(f"{SPARKLE}releaseNotesLink") is not None):
        raise UpdateError("The appcast must reference only the exact tagged ZIP, with inline notes.")
    verify_signature(key, b64(enclosure.get(f"{SPARKLE}edSignature"), 64), archive)


def check_info(info, enabled):
    required = {**POLICY, "ScribWaveUpdatesEnabled": enabled, "SUEnableAutomaticChecks": enabled}
    if (any(type(info.get(key)) is not type(value) or info[key] != value for key, value in required.items())
            or "SUPublicDSAKeyFile" in info or "SUPublicDSAKey" in info):
        raise UpdateError("The candidate has unexpected Sparkle policy settings.")
    fields = ("SUFeedURL", "SUPublicEDKey", "ScribWaveSignedChannelSHA256")
    if not enabled and any(key in info for key in fields):
        raise UpdateError("An inactive candidate cannot contain release channel settings.")


def activation_settings(feed_file):
    profile = read_profile()
    proof = verify_channel(feed_file, profile)
    return {
        **profile, "ScribWaveUpdatesEnabled": True, "SUEnableAutomaticChecks": True,
        "ScribWaveSignedChannelSHA256": proof["signedChannelSHA256"],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("feed", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--configure-info", type=Path, help="staged release Info.plist")
    mode.add_argument("--archive", type=Path, help="final notarized ZIP for validation of the first published feed")
    parser.add_argument("--tag", help="exact release tag corresponding to --archive")
    args = parser.parse_args()
    if (args.archive is None) != (args.tag is None):
        parser.error("--archive and --tag must be supplied together")
    try:
        if args.configure_info:
            info = plistlib.loads(args.configure_info.read_bytes())
            check_info(info, enabled=False)
            info.update(activation_settings(args.feed))
            args.configure_info.write_bytes(plistlib.dumps(info))
        else:
            print(json.dumps(verify_channel(args.feed, read_profile(), archive=args.archive, tag=args.tag),
                             indent=2, sort_keys=True))
        return 0
    except UpdateError as error:
        print(error, file=sys.stderr)
    except (OSError, ValueError, KeyError, TypeError, ET.ParseError):
        print("The Sparkle appcast or release profile could not be validated.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
