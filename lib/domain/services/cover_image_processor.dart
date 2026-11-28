/// Turns an image chosen as a book cover into the stored form.
abstract interface class CoverImageProcessor {
  /// Decodes the image at [sourcePath] (the first frame, for animations),
  /// scales it down so neither side exceeds [maxDimension], and writes it
  /// as a PNG at [outputPath]. Throws `CoverError(unreadableImage)` when the
  /// file is not a decodable image.
  Future<void> toCoverPng(
    String sourcePath,
    String outputPath, {
    required int maxDimension,
  });
}
