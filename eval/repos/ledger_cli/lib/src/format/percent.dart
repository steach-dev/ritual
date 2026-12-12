/// [share] (0..1) as a percentage with one decimal: `0.425` -> `42.5%`.
String formatPercent(double share) => '${(share * 100).toStringAsFixed(1)}%';
