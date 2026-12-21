# leancent

Split, allocate, and round money using integer arithmetic generated from Lean 4.
Amounts are in minor units, so 1234 US cents represent $12.34.

```sh
cargo add leancent
```

```rust
use leancent::{format, usd, Int};

fn main() {
    println!("{}", format(usd(Int::from(1234)))); // USD 12.34
}
```

See [lean-leancent](https://github.com/conao3/lean-leancent) for more examples,
the Lean proofs, and the tests for each language binding.
