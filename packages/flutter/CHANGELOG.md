# Changelog

## 2.0.3

- Bug Fixed on `flutter package : macos zcode.xcframework`

## 2.0.2

- FIX: Macos framework link issue

## 2.0.1

- Version bump to test the publishing flow

## 2.0.0

- **Styled codes.** Draw the ink as a solid color, a linear gradient or a radial gradient; round the corners of every
  module, space the modules apart, and set a background (or leave it transparent).
- **Center image.** Place a logo or icon in the middle of the code.
- Inks that are too light to scan are rejected with a clear error instead of producing a code that will not read.
- The standard black-and-white code is unchanged: it is still the default, and it scans exactly as before.

## 1.0.0

First stable release.

- Encrypted payloads, up to 3,400 bytes, text or raw binary.
- PIN protection on permanent and temporary codes.
- Temporary codes are rejected when expired, before anything is decrypted.
- Codes can be scanned at an angle, rotated and off-centre.
- Key ids, so an issuer can rotate secrets.
- Friendly API over the `zcode_core` native engine: `generatePermanent`, `generateTemporary`, `verifyImage`, `verifyImageAsync`.
- Works with Swift Package Manager or CocoaPods on iOS and macOS.
