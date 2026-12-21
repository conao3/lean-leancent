# leancent

Split, allocate, and round money using integer arithmetic generated from Lean 4.
Amounts are in minor units, so 1234 US cents represent $12.34.

```sh
npm install leancent
```

```ts
import { format, usd } from "leancent"

console.log(format(usd(1234n))) // USD 12.34
```

See [lean-leancent](https://github.com/conao3/lean-leancent) for more examples,
the Lean proofs, and the tests for each language binding.
