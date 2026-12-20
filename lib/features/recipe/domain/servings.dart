/// 仅换算明确的单个数量。区间、复合单位和「适量」等保留原文。
String scaledAmount(String amount, int original, int servings) {
  if (original == servings || original <= 0 || servings <= 0) return amount;
  final match = RegExp(
    r'^(半|[一二两三四五六七八九十]|\d+(?:\.\d+|/\d+)?)(\s*(?:公斤|千克|克|斤|两|毫升|升|kg|ml|g|l|大勺|小勺|勺|汤匙|茶匙|个|颗|根|片|块|把|只|枚|瓣|杯|碗|条|袋|盒|撮|段|张|粒|棵|朵|瓶|包)?)$',
    caseSensitive: false,
  ).firstMatch(amount.trim());
  if (match == null) return amount;
  final raw = match[1]!;
  final pieces = raw.split('/');
  const chinese = {
    '半': 0.5,
    '一': 1,
    '二': 2,
    '两': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
    '七': 7,
    '八': 8,
    '九': 9,
    '十': 10,
  };
  final value =
      chinese[raw] ??
      double.parse(pieces.first) /
          (pieces.length > 1 ? double.parse(pieces.last) : 1);
  final result = value * servings / original;
  if (!result.isFinite || result < 0.005) return amount;
  final rounded = result.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return '$rounded${match[2]}';
}
