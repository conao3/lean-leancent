# leancent

Type-safe money arithmetic, rounding, and allocation verified in Lean 4.
Amounts are signed arbitrary-precision minor-unit integers (`int`), so `10000` US cents represent `$100.00`.

```sh
uv add leancent  # or pip install leancent
```

```python
import leancent as lc

parts = lc.split(lc.usd(10000), 3)
assert parts is not None
print([lc.format_money(p) for p in parts])
# ['USD 33.34', 'USD 33.33', 'USD 33.33']

shares = lc.allocate(lc.usd(10000), [50, 30, 20])
assert shares is not None
print([lc.format_money(p) for p in shares])
# ['USD 50.00', 'USD 30.00', 'USD 20.00']

tax = lc.percent(lc.usd(200), lc.mk_rate(825, 2), lc.RoundingMode.halfEven)
print(lc.format_money(tax))  # USD 0.16
```

See [conao3/lean-leancent](https://github.com/conao3/lean-leancent) for the Lean 4 proofs, full API, and shared test suites.

## License

Apache-2.0. See [LICENSE](LICENSE).
