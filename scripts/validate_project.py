#!/usr/bin/env python3
"""No dependencies: verify source membership, IDs, assets, plist and scheme references."""
import json
import plistlib
import re
from pathlib import Path
from struct import unpack
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
project = (ROOT / "AuraDaysPhotos.xcodeproj/project.pbxproj").read_text()
sources = {p.name for p in (ROOT / "AuraDaysPhotos").glob("*.swift")}
build_sources = project.split("/* Begin PBXSourcesBuildPhase section */")[1].split("/* End PBXSourcesBuildPhase section */")[0]
registered = re.findall(r"/\* (\w+\.swift) in Sources \*/", build_sources)
assert set(registered) == sources, f"Unregistered or missing source: {sources ^ set(registered)}"
assert len(registered) == len(sources), "Duplicate source membership"
ids = re.findall(r"^\t\t([A-Fa-f0-9]{24}) (?:/\*.*?\*/ )?= \{", project, re.M)
assert len(ids) == len(set(ids)), "Duplicate Xcode object IDs"
for ref in re.findall(r"(?:fileRef|productReference|mainGroup|productRefGroup) = ([A-Fa-f0-9]{24})", project):
    assert ref in ids, f"Unresolved object {ref}"
info = plistlib.loads((ROOT / "AuraDaysPhotos/Info.plist").read_bytes())
assert info["CFBundleIdentifier"] == "$(PRODUCT_BUNDLE_IDENTIFIER)"
assert info["CFBundleShortVersionString"] == "$(MARKETING_VERSION)"
assert "NSPhotoLibraryAddUsageDescription" in info
for path in (ROOT / "AuraDaysPhotos/Assets.xcassets").rglob("Contents.json"):
    asset = json.loads(path.read_text())
    for item in asset.get("images", []):
        if "filename" in item:
            image = path.parent / item["filename"]
            assert image.exists(), f"Missing asset {image}"
            if path.parent.name == "AppIcon.appiconset":
                data = image.read_bytes()
                assert data[:8] == b"\x89PNG\r\n\x1a\n"
                assert unpack(">II", data[16:24]) == (1024, 1024)
                assert data[25] == 2, "App icon must be opaque RGB"
scheme = ElementTree.parse(ROOT / "AuraDaysPhotos.xcodeproj/xcshareddata/xcschemes/AuraDaysPhotos.xcscheme")
for ref in scheme.findall(".//BuildableReference"):
    assert ref.attrib["BlueprintIdentifier"] in ids
assert (ROOT / "Package.swift").is_file()
print(f"PASS: {len(sources)} Swift sources, unique project IDs, resources, icon, Info.plist, shared scheme")

manifest = ROOT / ".agents/skills/SOURCES.json"
if manifest.exists():
    skills = json.loads(manifest.read_text())
    assert len(skills) == 6
    for skill in skills:
        directory = manifest.parent / skill["skill"]
        assert (directory / "SKILL.md").is_file()
        assert (directory / "LICENSE.upstream").is_file()
        assert re.fullmatch(r"[0-9a-f]{40}", skill["commit"])
    print("PASS: 6 GitHub skills with upstream commit and license")
