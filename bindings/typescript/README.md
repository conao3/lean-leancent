# leancent

Type-safe money arithmetic, rounding, and allocation verified in Lean 4.
Amounts are signed arbitrary-precision minor-unit integers (`bigint`), so `10000n` US cents represent `$100.00`.

```sh
npm install leancent
```

```ts
import { allocate, format, mkRate, percent, split, usd } from "leancent"

console.log(split(usd(10000n), 3n)!.map(format))
// [ 'USD 33.34', 'USD 33.33', 'USD 33.33' ]

console.log(allocate(usd(10000n), [50n, 30n, 20n])!.map(format))
// [ 'USD 50.00', 'USD 30.00', 'USD 20.00' ]

console.log(format(percent(usd(200n), mkRate(825n, 2n), "halfEven")))
// 'USD 0.16'
```

See [conao3/lean-leancent](https://github.com/conao3/lean-leancent) for the Lean 4 proofs, full API, and shared test suites.

## License

Apache-2.0. See [LICENSE](LICENSE).
