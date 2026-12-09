/// Standard ISO/IEC 15417 Code 128B encoder producing bar/space module widths
/// shared across Flutter CustomPainter and printable HTML SVG sticker output.
class Code128Encoder {
  static const int _startCodeB = 104;
  static const int _stopCode = 106;

  /// Symbol patterns 0..106 (each 6 digits: bar, space, bar, space, bar, space;
  /// symbol 106 is Stop with 7 widths ending in final termination bar 2).
  static const List<String> _patterns = [
    '212222', '222122', '222221', '121223', '121322', '131222', '122213', '122312', // 0-7
    '132212', '221213', '221312', '231212', '112232', '122132', '122231', '113222', // 8-15
    '123122', '123221', '223211', '221132', '221231', '213212', '223112', '312131', // 16-23
    '311222', '321122', '321221', '312212', '322112', '322211', '212123', '212321', // 24-31
    '232121', '111323', '131123', '131321', '112313', '132113', '132311', '211313', // 32-39
    '231113', '231311', '112133', '112331', '132131', '113123', '113321', '133121', // 40-47
    '313121', '211331', '231131', '213113', '213311', '213131', '311123', '311321', // 48-55
    '331121', '312113', '312311', '332111', '314111', '221411', '431111', '111224', // 56-63
    '111422', '121124', '121421', '141122', '141221', '112214', '112412', '122114', // 64-71
    '122411', '142112', '142211', '241211', '221114', '413111', '241112', '134111', // 72-79
    '111242', '121142', '121241', '114212', '124112', '124211', '411212', '421112', // 80-87
    '421211', '212141', '214121', '412121', '111143', '111341', '131141', '114113', // 88-95
    '114311', '411113', '411311', '113141', '114131', '311141', '411131', '211412', // 96-103
    '211214', '211232', '2331112', // 104=Start B, 105=Start C, 106=Stop
  ];

  /// Returns an alternating list of bar/space module widths starting with a bar.
  static List<int> encodeWidths(String rawValue) {
    final sanitized = rawValue.trim().isEmpty ? 'SAMPLE' : rawValue.trim();
    final List<int> values = <int>[_startCodeB];
    int checksum = _startCodeB;

    for (int i = 0; i < sanitized.length; i++) {
      final code = sanitized.codeUnitAt(i);
      final sym = (code >= 32 && code <= 126) ? (code - 32) : 31; // '?' fallback
      values.add(sym);
      checksum += sym * (i + 1);
    }

    values.add(checksum % 103);
    values.add(_stopCode);

    final List<int> widths = <int>[];
    for (final sym in values) {
      final pat = _patterns[sym];
      for (int j = 0; j < pat.length; j++) {
        widths.add(pat.codeUnitAt(j) - 48);
      }
    }
    return widths;
  }

  /// Generates an inline SVG string for Code 128B bars (ready for HTML sticker printing).
  static String toSvg(
    String data, {
    double width = 240,
    double height = 56,
    int quietModules = 10,
  }) {
    final widths = encodeWidths(data);
    final totalModules = widths.fold<int>(0, (sum, w) => sum + w) + (quietModules * 2);
    final double moduleWidth = width / totalModules;

    final buffer = StringBuffer();
    buffer.write(
      '<svg xmlns="http://www.w3.org/2000/svg" width="$width" height="$height" '
      'viewBox="0 0 $width $height" shape-rendering="crispEdges">',
    );
    buffer.write('<rect x="0" y="0" width="$width" height="$height" fill="#FFFFFF"/>');

    double x = quietModules * moduleWidth;
    for (int i = 0; i < widths.length; i++) {
      final w = widths[i] * moduleWidth;
      if (i.isEven) {
        buffer.write(
          '<rect x="${x.toStringAsFixed(2)}" y="0" '
          'width="${w.toStringAsFixed(2)}" height="$height" fill="#0F172A"/>',
        );
      }
      x += w;
    }
    buffer.write('</svg>');
    return buffer.toString();
  }
}
