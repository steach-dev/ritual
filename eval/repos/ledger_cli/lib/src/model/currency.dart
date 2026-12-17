/// Currencies the ledger can print amounts in.
enum Currency {
  eur('€'),
  usd(r'$'),
  gbp('£');

  const Currency(this.symbol);

  /// Printed before the amount.
  final String symbol;

  /// The currency with ISO code [code], any case.
  static Currency parse(String code) => values.firstWhere(
    (currency) => currency.name == code.trim().toLowerCase(),
    orElse: () => throw FormatException('Unknown currency: $code'),
  );
}
