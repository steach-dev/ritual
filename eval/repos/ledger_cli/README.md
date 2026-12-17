# ledger

Track income and expenses from the terminal. Entries live in a CSV file
(`LEDGER_FILE`, default `~/.ledger.csv`); amounts print in `LEDGER_CURRENCY` (eur, usd, gbp).

```
ledger spend 12.50 groceries --note "Market" --tag weekly
ledger earn 2400 salary
ledger list --from 2026-01-01
ledger report --by category
ledger categories
ledger remove 7
```

Amounts are stored as integer cents. Library code lives in `lib/src`, one folder per concern:
`model`, `parse`, `format`, `store`, `report`, `commands`.
