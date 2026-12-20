package main

import (
	"fmt"
	"math/big"

	leancent "github.com/conao3/lean-leancent/bindings/go"
)

func main() {
	tenCents, err := leancent.Usd(big.NewInt(10))
	if err != nil {
		panic(err)
	}
	rawWeights := []int64{1, 1, 1, 1, 1, 1, 1, 1, 1, 91}
	weights := make([]*big.Int, len(rawWeights))
	for i, w := range rawWeights {
		weights[i] = big.NewInt(w)
	}
	shares, err := leancent.Allocate(tenCents, weights)
	if err != nil || shares == nil {
		panic("unexpected allocation error")
	}
	formatted := make([]string, len(*shares))
	for i, p := range *shares {
		formatted[i], err = leancent.Format(p)
		if err != nil {
			panic(err)
		}
	}
	fmt.Printf("allocate $0.10 by [1..1, 91]: %v\n", formatted)

	twoDollars, err := leancent.Usd(big.NewInt(200))
	if err != nil {
		panic(err)
	}
	taxRate, err := leancent.MkRate(big.NewInt(825), big.NewInt(2))
	if err != nil {
		panic(err)
	}
	taxEven, err := leancent.Percent(twoDollars, taxRate, leancent.HalfEven())
	if err != nil {
		panic(err)
	}
	taxUp, err := leancent.Percent(twoDollars, taxRate, leancent.HalfUp())
	if err != nil {
		panic(err)
	}
	sEven, _ := leancent.Format(taxEven)
	sUp, _ := leancent.Format(taxUp)
	fmt.Printf("8.25%% of $2.00: halfEven=%s, halfUp=%s\n", sEven, sUp)
}
