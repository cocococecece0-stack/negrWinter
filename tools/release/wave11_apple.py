"""Read-only checks for the optional host bridge. No Xcode project or build."""
import argparse
import platform
import subprocess
from pathlib import Path

from iphone_cache import ROOT, need

BUNDLE = "io.github.cocococecece0.negrwinter"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--typecheck", action="store_true", help="requires Apple's iPhoneOS SDK")
    args = parser.parse_args()
    ios = (ROOT/"export_presets.cfg").read_text().split('[preset.2]\n')[1].split('[preset.3]\n')[0]
    swift = ROOT/"platform/ios_launch/Wave5MediaStorage.swift"
    need('platform="iOS"' in ios and 'application/min_ios_version="15.0"' in ios and
         f'application/bundle_identifier="{BUNDLE}"' in ios and
         f'Bundle.main.bundleIdentifier == "{BUNDLE}"' in swift.read_text(), "device identity")
    print("IDENTITY_PASS", BUNDLE, "min iOS 15.0", flush=True)
    if not args.typecheck:
        return
    if platform.system()!="Darwin":
        raise SystemExit("BLOCKED iPhoneOS SDK requires macOS")
    sdk = Path(subprocess.check_output(["xcrun","--sdk","iphoneos","--show-sdk-path"], text=True).strip())
    need(sdk.is_dir() and "iPhoneOS.platform" in sdk.parts, "device SDK only")
    subprocess.run(["xcrun","--sdk","iphoneos","swiftc","-swift-version","5","-typecheck",
                    "-target","arm64-apple-ios15.0","-sdk",str(sdk),str(swift)],check=True)
    print("WAVE11_SWIFT_TYPECHECK_PASS")


if __name__=="__main__":
    main()
