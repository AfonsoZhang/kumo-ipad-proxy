#!/usr/bin/env bash
# Download the exact Libbox binary used by the checked-in Xcode project.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="1.14.3-r2"
URL="https://github.com/DE0CH/libbox-apple/releases/download/v${VERSION}/Libbox.xcframework.zip"
SHA256="34e6c61c583b9e6a40bc8666d373cb9a5be4005ccb436e9b269a220ad21e6bac"

work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

echo "Downloading Libbox ${VERSION}…"
curl -L --fail --retry 2 -o "${work}/Libbox.xcframework.zip" "${URL}"
echo "${SHA256}  ${work}/Libbox.xcframework.zip" | shasum -a 256 -c -

rm -rf "${ROOT}/Frameworks/Libbox.xcframework"
mkdir -p "${ROOT}/Frameworks"
unzip -q "${work}/Libbox.xcframework.zip" -d "${ROOT}/Frameworks"

# iOS-only app project: drop the unused macOS slice from the XCFramework manifest
# and directory to keep the repository small.
python3 - "${ROOT}/Frameworks/Libbox.xcframework" <<'PY'
import pathlib
import plistlib
import shutil
import sys

root = pathlib.Path(sys.argv[1])
info_path = root / "Info.plist"
info = plistlib.loads(info_path.read_bytes())
kept = []
for lib in info.get("AvailableLibraries", []):
    if lib.get("SupportedPlatform") == "macos":
        shutil.rmtree(root / lib["LibraryIdentifier"], ignore_errors=True)
    else:
        kept.append(lib)
info["AvailableLibraries"] = kept
info_path.write_bytes(plistlib.dumps(info))
print("Kept:", [lib["LibraryIdentifier"] for lib in kept])
PY

echo "Libbox ${VERSION} is ready in Frameworks/."
