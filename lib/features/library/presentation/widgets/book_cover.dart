import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_text_tokens.dart';
import '../../../../domain/entities/book.dart';
import '../../../../domain/entities/enums.dart';

/// A book's cover, drawn as a small book: rounded corners, a darker spine
/// on the left and a soft shadow (UI/UX §7.1, §8). Uses the publication's
/// own cover when there is one; otherwise draws a cover in one of a few
/// cloth colours, chosen from the book's id so it never changes, with the
/// title, author and, for PDF, a format tag.
class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.book,
    this.file,
    this.width = 48,
    this.height = 72,
  });

  final Book book;
  final File? file;
  final double width;
  final double height;

  /// Below this width the drawn cover shows no text; it would be too small
  /// to read and the title is shown beside it anyway.
  static const double _textWidth = 80;

  static const _radius = BorderRadius.all(Radius.circular(5));

  @override
  Widget build(BuildContext context) {
    final cloth = BookCloth.of(book.id);
    final drawn = _DrawnCover(
      book: book,
      cloth: cloth,
      showText: width >= _textWidth,
      scale: width / 110,
    );
    final image = file;
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: height,
        decoration: const BoxDecoration(
          borderRadius: _radius,
          boxShadow: [
            BoxShadow(
              color: Color(0x2E2A211D),
              offset: Offset(0, 1),
              blurRadius: 2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: _radius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (image == null)
                drawn
              else
                Image.file(
                  image,
                  fit: BoxFit.cover,
                  // Decode near display size to keep memory low in long lists.
                  cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
                      .round(),
                  errorBuilder: (_, _, _) => drawn,
                ),
              // The spine.
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 4 * (width / 110).clamp(0.5, 1.5),
                child: ColoredBox(color: cloth.spine),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A cover colour with its text colour and spine shade.
@immutable
class BookCloth {
  const BookCloth(this.background, this.text, this.spine);

  final Color background;
  final Color text;
  final Color spine;

  static const _ink = Color(0xFF2A211D);
  static const _cream = Color(0xFFF4EBDD);

  /// Butter, linen, ink, moss, umber and slate; text keeps at least 6:1.
  static const values = [
    BookCloth(Color(0xFFFFF0BF), _ink, Color(0x1F000000)),
    BookCloth(Color(0xFFD7D0C2), _ink, Color(0x1F000000)),
    BookCloth(Color(0xFF2A211D), _cream, Color(0x40000000)),
    BookCloth(Color(0xFF4F5B47), _cream, Color(0x33000000)),
    BookCloth(Color(0xFF6B4A3A), _cream, Color(0x33000000)),
    BookCloth(Color(0xFF3E4A4C), _cream, Color(0x33000000)),
  ];

  /// The cloth for [bookId]. FNV-1a, because `String.hashCode` is not
  /// guaranteed to be stable between runs.
  static BookCloth of(String bookId) {
    var hash = 0x811C9DC5;
    for (final unit in bookId.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return values[hash % values.length];
  }
}

class _DrawnCover extends StatelessWidget {
  const _DrawnCover({
    required this.book,
    required this.cloth,
    required this.showText,
    required this.scale,
  });

  final Book book;
  final BookCloth cloth;
  final bool showText;
  final double scale;

  @override
  Widget build(BuildContext context) {
    if (!showText) return ColoredBox(color: cloth.background);
    final isPdf = book.format == PublicationFormat.pdf;
    final author = book.authors.isEmpty ? null : book.authors.first;
    final small = TextStyle(
      fontFamily: AppTextTokens.sans,
      fontSize: 9 * scale,
      height: 12 / 9,
      color: cloth.text,
    );
    // The cover is a picture of a book, so its text keeps its size when
    // the system text size changes; the title is also announced and shown
    // in larger text elsewhere.
    return MediaQuery.withNoTextScaling(
      child: ColoredBox(
        color: cloth.background,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            9 * scale,
            10 * scale,
            9 * scale,
            10 * scale,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final lineHeight = 15 * scale;
                    final lines = (constraints.maxHeight / lineHeight)
                        .floor()
                        .clamp(1, 12);
                    return Text(
                      book.title,
                      maxLines: lines,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextTokens.serifStyle(
                        13 * scale,
                        height: 15 / 13,
                        color: cloth.text,
                      ),
                    );
                  },
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: author == null
                        ? const SizedBox.shrink()
                        : Text(
                            author,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: small,
                          ),
                  ),
                  if (isPdf)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFCF6),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 5 * scale,
                          vertical: 2 * scale,
                        ),
                        child: Text(
                          'PDF',
                          style: small.copyWith(
                            color: BookCloth._ink,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.05 * 9 * scale,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
