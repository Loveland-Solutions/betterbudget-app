"""Read-only checks for an existing BetterBudget Mac app. No build or upload."""

import argparse
from pathlib import Path
import plistlib
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
BUNDLE = "com.lovelandsolutions.betterbudget"
DEBUG = ("com.apple.security.get-task-allow", "get-task-allow")
DISTRIBUTION = ("Apple Distribution:", "3rd Party Mac Developer Application:")


def run(*args):
    return subprocess.run(args, cwd=ROOT, check=True, stdout=subprocess.PIPE)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_slice(arch, details, rights, team, development):
    def field(key):
        return next((line[len(key) + 1:] for line in details.splitlines()
                     if line.startswith(key + "=")), "")

    def check(condition, message):
        require(condition, f"{arch}: {message}")

    check(field("Identifier") == BUNDLE and field("TeamIdentifier") == team,
          "wrong signing identifier or team")
    app_id = f"{team}.{BUNDLE}"
    check(rights.get("com.apple.application-identifier") == app_id,
          "unexpected application identifier")
    check(rights.get("keychain-access-groups") == [app_id],
          "unexpected keychain groups")
    check(rights.get("com.apple.security.app-sandbox") is True,
          "App Sandbox must be enabled")
    check(not any(k.startswith("com.apple.security.network.") for k in rights),
          "network entitlement present")
    files = {"com.apple.security.files.bookmarks.app-scope",
             "com.apple.security.files.user-selected.read-write"}
    check(all(rights.get(k) is True for k in files), "missing file access")
    for key in rights:
        if key.startswith(("com.apple.security.files.", "com.apple.security.temporary-exception.")):
            check(key in files, f"unexpected permission: {key}")

    debug = any(rights.get(k, False) is not False for k in DEBUG)
    signer = field("Authority")
    if development:
        check(signer.startswith("Apple Development:"), "expected Apple Development")
    else:
        check(not debug, "debugger access enabled (get-task-allow)")
        check(signer.startswith(DISTRIBUTION), "expected an App Store distribution signature")
    print(f"{arch}: {signer.split(':')[0]}, debugger access {'on' if debug else 'off'}")


def version_tuple(value):
    require(re.fullmatch(r"\d+(?:\.\d+){0,2}", value), f"invalid macOS version: {value}")
    return tuple(int(n) for n in value.split(".")) + (0,) * (2 - value.count("."))


def check_minimum(binary, arch, commands, supported):
    # Read load commands from each slice, including libraries loaded through
    # Dart FFI that aren't linked directly by the Runner executable.
    match = re.search(r"cmd LC_BUILD_VERSION\s+cmdsize \d+\s+platform \S+\s+minos ([\d.]+)"
                      r"|cmd LC_VERSION_MIN_MACOSX\s+cmdsize \d+\s+version ([\d.]+)", commands)
    require(match, f"{binary} ({arch}): no macOS deployment target")
    minimum = match.group(1) or match.group(2)
    require(version_tuple(minimum) <= version_tuple(supported),
            f"{binary} ({arch}) requires macOS {minimum}, app advertises {supported}")


def verify(app, development):
    contents = app / "Contents"
    require(app.is_dir() and app.suffix == ".app", "expected a .app directory")
    run("/usr/bin/codesign", "--verify", "--deep", "--strict", "--all-architectures",
        "-R=anchor apple generic", app)
    project = (ROOT / "macos/Runner.xcodeproj/project.pbxproj").read_text()
    team = re.search(r"DEVELOPMENT_TEAM = ([A-Z0-9]+);", project)
    version = re.search(r"^version: *([^+\s]+)", (ROOT / "pubspec.yaml").read_text(), re.M)
    require(team and version, "missing Xcode team or pubspec version")
    team, version = team.group(1), version.group(1)
    require(run("/usr/bin/git", "rev-parse", "--is-shallow-repository").stdout.strip() == b"false",
            "need full git history to check the build number")
    build = run("/usr/bin/git", "rev-list", "--count", "HEAD").stdout.decode().strip()
    info = plistlib.loads((contents / "Info.plist").read_bytes())
    for key, expected in (("CFBundleIdentifier", BUNDLE),
                          ("CFBundleShortVersionString", version),
                          ("CFBundleVersion", build)):
        require(info.get(key) == expected, f"{key}: expected {expected}, got {info.get(key)}")

    def architectures(binary):
        return run("/usr/bin/lipo", "-archs", binary).stdout.decode().split()

    executable = contents / "MacOS" / "BetterBudget"
    binaries = [executable]
    archs = architectures(executable)
    require(archs, "no executable architectures")
    frameworks = contents / "Frameworks"
    for name in ("App", "FlutterMacOS"):
        require((frameworks / f"{name}.framework").is_dir(), f"missing {name}.framework")
    for framework in frameworks.glob("*.framework"):
        binary = framework / framework.stem
        binaries.append(binary)
        missing = set(archs) - set(architectures(binary))
        require(not missing, f"{framework.name} missing {sorted(missing)}")
    for arch in archs:
        result = subprocess.run(
            ["/usr/bin/codesign", "-d", "--arch", arch, "-vvv", "--entitlements", "-", "--xml", app],
            check=True, capture_output=True)
        check_slice(arch, result.stderr.decode(), plistlib.loads(result.stdout), team, development)
    supported = info.get("LSMinimumSystemVersion")
    require(supported, "missing LSMinimumSystemVersion")
    for binary in binaries:
        for arch in archs:
            commands = run("/usr/bin/otool", "-arch", arch, "-l", binary).stdout.decode()
            check_minimum(binary.name, arch, commands, supported)
    targets = set(re.findall(r"MACOSX_DEPLOYMENT_TARGET = ([\d.]+);", project))
    require(targets == {supported}, f"app minimum macOS {supported} differs from Xcode {targets}")
    kind = "development only" if development else "distribution signature"
    print(f"BetterBudget {version} ({build}) passed local checks ({kind}).")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--development", action="store_true",
                        help="expect Apple Development signing and allow debugger access")
    parser.add_argument("app", type=Path)
    args = parser.parse_args()
    try:
        verify(args.app.resolve(), args.development)
    except (OSError, ValueError, plistlib.InvalidFileException, subprocess.CalledProcessError) as error:
        sys.exit(f"Mac verification failed: {error}")
