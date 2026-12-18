package main

import (
	"fmt"
	"math/big"

	lc "github.com/conao3/lean-leancents/bindings/go/generated/leancents"
)

func main() {
	m, err := lc.Usd(big.NewInt(10))
	if err != nil {
		panic(err)
	}
	ws := []*big.Int{
		big.NewInt(1), big.NewInt(1), big.NewInt(1), big.NewInt(1), big.NewInt(1),
		big.NewInt(1), big.NewInt(1), big.NewInt(1), big.NewInt(1), big.NewInt(91),
	}
	shares, err := lc.AllocateQ(m, ws)
	if err != nil || shares == nil {
		panic(err)
	}
	out := make([]string, len(*shares))
	for i, s := range *shares {
		out[i], err = lc.Format(s)
		if err != nil {
			panic(err)
		}
	}
	fmt.Println("allocate $0.10 by [1..1, 91]:", out)

	two, _ := lc.Usd(big.NewInt(200))
	rate, _ := lc.MkRate(big.NewInt(825), big.NewInt(2))
	taxEven, _ := lc.Percent(two, rate, lc.LeanCentsRoundingModeHalfEven())
	taxUp, _ := lc.Percent(two, rate, lc.LeanCentsRoundingModeHalfUp())
	fEven, _ := lc.Format(taxEven)
	fUp, _ := lc.Format(taxUp)
	fmt.Printf("8.25%% of $2.00: halfEven=%s, halfUp=%s\n", fEven, fUp)
}
