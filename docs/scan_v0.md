# Scan & Go v0

This prototype implements offline camera capture, card quadrilateral detection, and perspective normalization.

Flow:
- From Home, tap "Scan Card" to open the camera (iOS first).
- Capture a photo of a single card on a flat, well-lit, high-contrast background.
- The result screen shows the original image with a quad overlay and a normalized upright crop (~750x1050).
- If detection fails, you get a clear message and can retake.

Implementation notes:
- Uses `camera` for capture and preview.
- Uses Dart `image` for image processing (grayscale, Sobel edges, Otsu threshold, connected components, convex hull, quad selection).
- Perspective warp via a simple homography solve and bilinear sampling in pure Dart.
- Heavy work can be moved off the UI thread if needed (e.g., `compute`).

Tips for best results:
- Place the card on a flat, uniform surface.
- Avoid glare and shadows; diffuse lighting helps.
- Ensure the card fills a substantial portion of the frame.

Future work:
- Improve contour approximation and rectangle validation.
- Add OCR/matching and quality heuristics.
- Add on-device caching and pipelines.

