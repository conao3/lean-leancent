# leancent

Type-safe money arithmetic, rounding, and allocation verified in Lean 4.
Amounts are signed arbitrary-precision minor-unit integers (`Int`), so `10000` US cents represent `$100.00`.

```sh
cargo add leancent
```

```rust
use leancent::{allocate, format, mk_rate, percent, split, usd, Int, Nat, RoundingMode};

fn main() {
    let parts = split(usd(Int::from(10000)), Nat::from(3_u64)).expect("non-zero divisor");
    println!("{:?}", parts.into_iter().map(format).collect::<Vec<_>>());
    // ["USD 33.34", "USD 33.33", "USD 33.33"]

    let ws: Vec<Nat> = [50_u64, 30, 20].into_iter().map(Nat::from).collect();
    let shares = allocate(usd(Int::from(10000)), ws).expect("positive weight sum");
    println!("{:?}", shares.into_iter().map(format).collect::<Vec<_>>());
    // ["USD 50.00", "USD 30.00", "USD 20.00"]

    let tax = percent(usd(Int::from(200)), mk_rate(Nat::from(825_u64), Nat::from(2_u64)), RoundingMode::HalfEven);
    println!("{}", format(tax)); // USD 0.16
}
```

See [conao3/lean-leancent](https://github.com/conao3/lean-leancent) for the Lean 4 proofs, full API, and shared test suites.

## License

Apache-2.0. See [LICENSE](LICENSE).
