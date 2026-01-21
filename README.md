# rolodex

A new Flutter project.

## Scan & Go v0 (Camera + Card Detection)

Offline card scanning prototype:

- Home → Scan Card opens the camera.
- Capture a card on a flat, well-lit background.
- Result shows: original photo with quad overlay and a normalized upright crop.
- On failure, a clear message appears and you can retake.

Known limitations:
- Flat surface preferred.
- Glare hurts edge detection.
- Background contrast helps.
- No OCR or card matching yet.

See `docs/scan_v0.md` for more details.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
