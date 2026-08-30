import 'package:flutter/material.dart';

class LegalText extends StatelessWidget {
  const LegalText({super.key, required this.content});

  final String content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = const Color(0xFF2563EB);

    final children = <Widget>[];
    final paragraphs = content
        .split('\n')
        .map((line) => _stripMarkdownLink(line.trim()))
        .toList();

    for (final line in paragraphs) {
      if (line.isEmpty) {
        children.add(const SizedBox(height: 12));
      } else if (line.startsWith('# ')) {
        children.addAll([
          Text(
            line.substring(2),
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: primaryColor,
              fontSize: 22,
            ),
          ),
          const SizedBox(height: 16),
        ]);
      } else if (line.startsWith('## ')) {
        children.addAll([
          const SizedBox(height: 8),
          Text(
            line.substring(3),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: primaryColor,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 8),
        ]);
      } else if (line.startsWith('* ')) {
        children.add(Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(right: 10, top: 1),
                child: Text(
                  '\u2022',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: Text(
                  line.substring(2),
                  style: const TextStyle(fontSize: 15, height: 1.55),
                ),
              ),
            ],
          ),
        ));
      } else {
        children.add(Text(
          line.trim(),
          style: const TextStyle(fontSize: 15, height: 1.6),
        ));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

String _stripMarkdownLink(String line) {
  return line.replaceAllMapped(
    RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
    (m) => m.group(1) ?? m.group(0)!,
  );
}