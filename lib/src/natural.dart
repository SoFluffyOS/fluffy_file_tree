/// Compares two names the way people expect files to sort: without case,
/// and with runs of digits compared by value, so `file 2` comes before
/// `file 10`.
int compareNatural(String a, String b) =>
    compareNaturalLower(a.toLowerCase(), b.toLowerCase(), a, b);

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

/// [compareNatural] for names already in lower case ([lowerA], [lowerB]),
/// falling back to the original names ([a], [b]) to break ties.
int compareNaturalLower(String lowerA, String lowerB, String a, String b) {
  final x = lowerA;
  final y = lowerB;
  var i = 0;
  var j = 0;
  while (i < x.length && j < y.length) {
    final cx = x.codeUnitAt(i);
    final cy = y.codeUnitAt(j);
    if (!_isDigit(cx) || !_isDigit(cy)) {
      if (cx != cy) {
        return cx - cy;
      }
      i++;
      j++;
      continue;
    }
    // Numbers of any length compare by value without parsing: past leading
    // zeros, the longer run is larger, and equal lengths compare digit by
    // digit.
    while (i + 1 < x.length &&
        x.codeUnitAt(i) == 0x30 &&
        _isDigit(x.codeUnitAt(i + 1))) {
      i++;
    }
    while (j + 1 < y.length &&
        y.codeUnitAt(j) == 0x30 &&
        _isDigit(y.codeUnitAt(j + 1))) {
      j++;
    }
    var endI = i;
    var endJ = j;
    while (endI < x.length && _isDigit(x.codeUnitAt(endI))) {
      endI++;
    }
    while (endJ < y.length && _isDigit(y.codeUnitAt(endJ))) {
      endJ++;
    }
    final byLength = (endI - i) - (endJ - j);
    if (byLength != 0) {
      return byLength;
    }
    for (var k = 0; k < endI - i; k++) {
      final digit = x.codeUnitAt(i + k) - y.codeUnitAt(j + k);
      if (digit != 0) {
        return digit;
      }
    }
    i = endI;
    j = endJ;
  }
  final rest = (x.length - i) - (y.length - j);
  return rest != 0 ? rest : a.compareTo(b);
}
