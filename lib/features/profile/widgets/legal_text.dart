import 'package:flutter/material.dart';

class LegalText extends StatelessWidget {
  const LegalText({super.key, required this.content});

  final String content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = const Color(0xFF0B2463);
    final accentBlue = const Color(0xFF2563EB);
    final textColor = const Color(0xFF334155);

    final children = <Widget>[];
    final lines = content
        .split('\n')
        .map((line) => _stripMarkdownLink(line.trim()))
        .toList();

    for (final line in lines) {
      if (line.isEmpty) {
        children.add(const SizedBox(height: 10));
      } else if (line.startsWith('# ')) {
        final titleText = _stripStars(line.substring(2));
        children.addAll([
          Text(
            titleText,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
              color: primaryColor,
              fontSize: 22,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 3,
            width: 44,
            decoration: BoxDecoration(
              color: accentBlue,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
        ]);
      } else if (line.startsWith('## ')) {
        final sectionText = _stripStars(line.substring(3));
        children.addAll([
          const SizedBox(height: 14),
          Text(
            sectionText,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: primaryColor,
              fontSize: 16.5,
            ),
          ),
          const SizedBox(height: 8),
        ]);
      } else if (line.startsWith('* ') || line.startsWith('- ')) {
        final itemContent = line.substring(2);
        children.add(Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(right: 10, top: 7),
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accentBlue,
                  shape: BoxShape.circle,
                ),
              ),
              Expanded(
                child: _buildRichText(
                  itemContent,
                  baseStyle: TextStyle(fontSize: 14, height: 1.55, color: textColor),
                ),
              ),
            ],
          ),
        ));
      } else {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _buildRichText(
            line,
            baseStyle: TextStyle(fontSize: 14, height: 1.6, color: textColor),
          ),
        ));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildRichText(String text, {required TextStyle baseStyle}) {
    final spans = <InlineSpan>[];
    final regex = RegExp(r'\*\*(.*?)\*\*');
    int lastMatchEnd = 0;

    for (final Match match in regex.allMatches(text)) {
      if (match.start > lastMatchEnd) {
        final plain = _stripStars(text.substring(lastMatchEnd, match.start));
        if (plain.isNotEmpty) {
          spans.add(TextSpan(text: plain, style: baseStyle));
        }
      }
      final boldContent = match.group(1);
      if (boldContent != null && boldContent.isNotEmpty) {
        final cleanBold = _stripStars(boldContent);
        spans.add(TextSpan(
          text: cleanBold,
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ));
      }
      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < text.length) {
      final plain = _stripStars(text.substring(lastMatchEnd));
      if (plain.isNotEmpty) {
        spans.add(TextSpan(text: plain, style: baseStyle));
      }
    }

    if (spans.isEmpty) {
      return Text(_stripStars(text), style: baseStyle);
    }

    return Text.rich(
      TextSpan(children: spans),
    );
  }

  static String _stripStars(String text) {
    return text.replaceAll('*', '').trim();
  }
}

String _stripMarkdownLink(String line) {
  return line.replaceAllMapped(
    RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
    (m) => m.group(1) ?? m.group(0)!,
  );
}
