# leancent

Type-safe money arithmetic, rounding, and allocation verified in Lean 4.
Amounts are signed arbitrary-precision minor-unit integers (`*big.Int`), so `10000` US cents represent `$100.00`.

```sh
go get github.com/conao3/lean-leancent/bindings/go@latest
```

```go
package main

import (
	"fmt"
	"math/big"

	leancent "github.com/conao3/lean-leancent/bindings/go"
)

func main() {
	hundred, _ := leancent.Usd(big.NewInt(10000))
	parts, _ := leancent.Split(hundred, big.NewInt(3))
	for _, p := range *parts {
		s, _ := leancent.Format(p)
		fmt.Println(s) // USD 33.34, USD 33.33, USD 33.33
	}

	weights := []*big.Int{big.NewInt(50), big.NewInt(30), big.NewInt(20)}
	shares, _ := leancent.Allocate(hundred, weights)
	for _, p := range *shares {
		s, _ := leancent.Format(p)
		fmt.Println(s) // USD 50.00, USD 30.00, USD 20.00
	}
}
```

## Equality note

`TaggedMoney` and `Rate` store arbitrary-precision integers as `*big.Int` pointers. Go's `==` operator compares pointer addresses on those fields rather than numeric values, so compare `.Currency` and `.Amount.Cmp(...) == 0` (or `.Mantissa.Cmp(...) == 0` and `.Exponent.Cmp(...) == 0`) instead of `==`.

See [conao3/lean-leancent](https://github.com/conao3/lean-leancent) for the Lean 4 proofs, full API, and shared test suites.

## License

Apache-2.0. See [LICENSE](LICENSE).
