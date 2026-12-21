# leancent

Split, allocate, and round money using integer arithmetic generated from Lean 4.
Amounts are in minor units, so 1234 US cents represent $12.34.

```sh
uv add leancent  # or pip install leancent
```

```python
import leancent

print(leancent.format_money(leancent.usd(1234)))  # USD 12.34
```

See [lean-leancent](https://github.com/conao3/lean-leancent) for more examples,
the Lean proofs, and the tests for each language binding.
