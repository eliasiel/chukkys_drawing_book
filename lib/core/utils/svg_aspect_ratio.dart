/// Best-effort width/height from an SVG asset string (viewBox preferred).
double? parseSvgAspectRatio(String svgSource) {
  final vb = RegExp(
    r'''viewBox\s*=\s*['"]([^'"]+)['"]''',
    caseSensitive: false,
  ).firstMatch(svgSource);
  if (vb != null) {
    final parts = vb
        .group(1)!
        .trim()
        .split(RegExp(r'[\s,]+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.length >= 4) {
      final w = double.tryParse(parts[2]);
      final h = double.tryParse(parts[3]);
      if (w != null && h != null && w > 0 && h > 0) {
        return w / h;
      }
    }
  }

  final start = svgSource.toLowerCase().indexOf('<svg');
  if (start < 0) return null;
  final headEnd = (start + 1200).clamp(0, svgSource.length);
  final head = svgSource.substring(start, headEnd);

  final wAttr = RegExp(
    r'''\bwidth\s*=\s*['"]([^'"]+)['"]''',
    caseSensitive: false,
  ).firstMatch(head);
  final hAttr = RegExp(
    r'''\bheight\s*=\s*['"]([^'"]+)['"]''',
    caseSensitive: false,
  ).firstMatch(head);
  if (wAttr != null && hAttr != null) {
    final w = _parseSvgLength(wAttr.group(1)!);
    final h = _parseSvgLength(hAttr.group(1)!);
    if (w != null && h != null && w > 0 && h > 0) {
      return w / h;
    }
  }
  return null;
}

double? _parseSvgLength(String raw) {
  final s = raw.trim().toLowerCase();
  if (s.endsWith('%')) return null;
  final n = double.tryParse(s.replaceAll(RegExp(r'px|pt|em|mm|cm|in'), ''));
  return n;
}
