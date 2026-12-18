package main

import (
	"fmt"
	"math/big"

	leancents "github.com/conao3/lean-leancents/bindings/go"
)

func main() {
	tenCents, err := leancents.Usd(big.NewInt(10))
	if err != nil {
		panic(err)
	}
	rawWeights := []int64{1, 1, 1, 1, 1, 1, 1, 1, 1, 91}
	weights := make([]*big.Int, len(rawWeights))
	for i, w := range rawWeights {
		weights[i] = big.NewInt(w)
	}
	shares, err := leancents.Allocate(tenCents, weights)
	if err != nil || shares == nil {
		panic("unexpected allocation error")
	}
	formatted := make([]string, len(*shares))
	for i, p := range *shares {
		formatted[i], err = leancents.Format(p)
		if err != nil {
			panic(err)
		}
	}
	fmt.Printf("allocate $0.10 by [1..1, 91]: %v\n", formatted)

	twoDollars, err := leancents.Usd(big.NewInt(200))
	if err != nil {
		panic(err)
	}
	taxRate, err := leancents.MkRate(big.NewInt(825), big.NewInt(2))
	if err != nil {
		panic(err)
	}
	taxEven, err := leancents.Percent(twoDollars, taxRate, leancents.HalfEven())
	if err != nil {
		panic(err)
	}
	taxUp, err := leancents.Percent(twoDollars, taxRate, leancents.HalfUp())
	if err != nil {
		panic(err)
	}
	sEven, _ := leancents.Format(taxEven)
	sUp, _ := leancents.Format(taxUp)
	fmt.Printf("8.25%% of $2.00: halfEven=%s, halfUp=%s\n", sEven, sUp)
}
