# Changelog

## 2.0.4

Fixes macOS builds of apps that use the Flutter package.

- **Fixed: macOS release builds failed to sign** with `zcode.framework: code object is not signed at all`.
  pub.dev does not keep symlinks, so the versioned macOS framework (`Versions/Current`, `zcode`, `Resources`) was
  published as plain copies, which codesign rejects. The macOS framework now ships as
  `macos/zcode_core/Frameworks/zcode.xcframework.zip`; the symlinks are restored when it is unpacked.
- Swift Package Manager uses the zip directly (`binaryTarget(path:)`). CocoaPods unpacks it when the podspec is
  loaded, so `pod install` works as before.
- iOS, Android, Linux, Windows and Node are unchanged. The C core, public API and wire format are unchanged.
- Release tooling: `scripts/build-binaries.sh` now produces the zip; `scripts/test-macos-framework.sh` verifies that
  the symlinks survive and that the unzipped framework is excluded from the package;
  `scripts/fix-macos-framework.sh` repairs the packaging automatically (`scripts/test-packages.sh --fix`).

## 2.0.3

- Bug Fixed on `flutter package : macos zcode.xcframework`

## 2.0.2

- FIX: Macos framework link issue

## 2.0.1

- Version bump to test the publishing flow

## 2.0.0

First release of the Node package.

- Generate and scan zCodes from Node.js, Deno, Bun and browsers: encrypted, optionally PIN-protected, optionally expiring.
- **Styled codes**: solid, linear and radial fills, rounded modules, gaps, a background, and a logo in the middle.
- Results with `isValid` / `needsPin`, the payload as text or bytes, and a non-secret header even for codes that could not be read.
- `grayscaleFromRgba` turns canvas or camera pixels into the grayscale the engine reads.
- Typed (TypeScript), CommonJS and ESM.

## 1.0.0

First stable release.

- Encrypted payloads, up to 3,400 bytes, text or raw binary.
- PIN protection on permanent and temporary codes.
- Temporary codes are rejected when expired, before anything is decrypted.
- Codes can be scanned at an angle, rotated and off-centre.
- Key ids, so an issuer can rotate secrets.
- Friendly API over the `zcode_core` native engine: `generatePermanent`, `generateTemporary`, `verifyImage`, `verifyImageAsync`.
- Works with Swift Package Manager or CocoaPods on iOS and macOS.
