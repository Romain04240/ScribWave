# SPDX-License-Identifier: GPL-3.0-only
"""Exercise the first release's signed-channel gate without Keychain access."""

import base64
import hashlib
import plistlib
import sys
import tempfile
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import release
import release_updates as updates


def reject(message, action, *args, **kwargs):
    try:
        action(*args, **kwargs)
    except (updates.UpdateError, release.ReleaseError) as error:
        assert message in str(error), str(error)
    else:
        raise AssertionError(f"Expected a rejection containing {message}")


# RFC 8032 §7.1, test vector 2. Public key, message and signature only.
public_key = bytes.fromhex("3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c")
signature = bytes.fromhex(
    "92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da"
    "085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00"
)
signature_text = base64.b64encode(signature).decode()
root_xml = (
    '<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"'
    ' xmlns:atom="http://www.w3.org/2005/Atom"><channel>'
    f'<atom:link rel="self" href="{updates.FEED_URL}"/>'
    f'<sparkle:bundleIdentifier>{updates.BUNDLE_ID}</sparkle:bundleIdentifier>'
    '{item}</channel></rss>'
)
profile = updates.read_profile()
assert updates.FEED_URL in (ROOT / "Sources/BetterWisprCore/Domain/ScribWaveIdentity.swift").read_text()
info = plistlib.loads((ROOT / "Resources/Info.plist").read_bytes())
updates.check_info(info, enabled=False)

with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    feed = root / "appcast.xml"
    app = root / "ScribWave.app"
    (app / "Contents").mkdir(parents=True)
    (app / "Contents/Info.plist").write_bytes(plistlib.dumps(info))
    reject("requires an effective signed", release.check_bundle, app, require_updates=True)
    reject("unexpected Sparkle policy", release.check_bundle, app, feed, require_updates=True)

    def write_feed(xml):
        body = xml.encode()
        feed.write_bytes(body + (
            f"<!-- sparkle-signatures:\nedSignature: {signature_text}\nlength: {len(body)}\n-->\n"
        ).encode())

    message = root / "message"
    message.write_bytes(b"\x72")
    updates.verify_signature(public_key, signature, message)
    message.write_bytes(b"\x73")
    reject("Ed25519 verification failed", updates.verify_signature, public_key, signature, message)

    xml = root_xml.format(item="")
    feed.write_text(xml)
    reject("lacks a valid Sparkle signature", updates.activation_settings, feed)
    write_feed(xml)
    reject("Ed25519 verification failed", updates.activation_settings, feed)

    # Exercise channel, item and bundle binding separately from the real signature tests above.
    with patch.object(updates, "verify_signature") as verifier:
        proof = updates.verify_channel(feed, profile)
        assert proof["signedChannelSHA256"] == hashlib.sha256(feed.read_bytes()).hexdigest()
        assert proof["publicKeySHA256"] == hashlib.sha256(base64.b64decode(profile["SUPublicEDKey"])).hexdigest()
        assert verifier.call_count == 1
        activated = {**info, **updates.activation_settings(feed)}
        updates.check_info(activated, enabled=True)
        reject("unexpected Sparkle policy", updates.check_info, activated, enabled=False)
        (app / "Contents/Info.plist").write_bytes(plistlib.dumps({
            **activated, "ScribWaveSignedChannelSHA256": "0" * 64,
        }))
        reject("does not match", release.check_bundle, app, feed, require_updates=True)
        (app / "Contents/Info.plist").write_bytes(plistlib.dumps(activated))
        for relative, identifier in release.TARGETS[1:4]:
            if relative == release.UPDATER:
                nested_info = app / relative / "Contents/Info.plist"
            else:
                versions = app / relative / "Versions"
                revision = "B" if relative == release.SPARKLE else "A"
                versions.mkdir(parents=True, exist_ok=True)
                (versions / "Current").symlink_to(revision)
                nested_info = versions / revision / "Resources/Info.plist"
            nested_info.parent.mkdir(parents=True, exist_ok=True)
            nested_info.write_bytes(plistlib.dumps({
                "CFBundleIdentifier": identifier, "CFBundleExecutable": relative.stem,
                "CFBundleShortVersionString": "2.11.1",
            }))
        assert release.check_bundle(app, feed, require_updates=True) == (
            info["CFBundleShortVersionString"], info["CFBundleVersion"],
        )
        write_feed(xml.replace(updates.FEED_URL, updates.FEED_URL.replace("/beta/", "/other/")))
        reject("exact bundle and channel", updates.verify_channel, feed, profile)
        write_feed(xml.replace(updates.BUNDLE_ID, "fr.example.other"))
        reject("exact bundle and channel", updates.verify_channel, feed, profile)
        write_feed(root_xml.format(item="<item/>"))
        reject("empty of update offers", updates.verify_channel, feed, profile)

        archive = root / "ScribWave.zip"
        archive.write_bytes(b"fake-zip")
        version = (ROOT / "VERSION").read_text().strip()
        tag = f"v{version}-beta.1"
        url = f"{updates.REPO_URL}/releases/download/{tag}/{archive.name}"
        offer = (
            f'<item><sparkle:version>{info["CFBundleVersion"]}</sparkle:version>'
            f'<sparkle:shortVersionString>{version}</sparkle:shortVersionString>'
            f'<enclosure url="{url}" length="{archive.stat().st_size}" sparkle:edSignature="{signature_text}"/>'
            '</item>'
        )
        write_feed(root_xml.format(item=offer))
        published = updates.verify_channel(feed, profile, archive=archive, tag=tag)
        assert published["archiveSHA256"] == hashlib.sha256(archive.read_bytes()).hexdigest()
        assert verifier.call_args.args[2] == archive
        reject("exact tagged ZIP", updates.verify_channel, feed, profile, archive=archive, tag=f"v{version}-beta.2")
        offer_without_match = offer.replace(f'>{info["CFBundleVersion"]}<', '>999<')
        write_feed(root_xml.format(item=offer_without_match))
        reject("release version and build", updates.verify_channel, feed, profile, archive=archive, tag=tag)
        stable_tag = f"scribwave-v{version}"
        write_feed(root_xml.format(item=offer.replace(f"/{tag}/", f"/{stable_tag}/")))
        stable = updates.verify_channel(feed, profile, archive=archive, tag=stable_tag)
        assert stable["tag"] == stable_tag
        assert stable["archiveSHA256"] == published["archiveSHA256"]
        reject("exact ScribWave release tag", updates.verify_channel, feed, profile, archive=archive, tag=f"v{version}")
        reject("exact ScribWave release tag", updates.verify_channel, feed, profile, archive=archive, tag="scribwave-v9.9.9")

print("Signed channel gate, RFC 8032 verification and exact first-offer binding passed.")
