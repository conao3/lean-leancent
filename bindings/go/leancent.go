// Package leancent provides money arithmetic, rounding, and allocation generated from
// definitions proved in Lean 4. Amounts are whole minor units: cents for USD, yen for JPY.
//
// A nil result with a nil error means that the operation has no answer: the currencies differ
// in Add, Sub, or Total, or the divisor, denominator, part count, or weight sum is zero. An
// error means that an argument is invalid, such as a nil or negative *big.Int where a natural
// number is required.
package leancent

import (
	"math/big"

	lc "github.com/conao3/lean-leancent/bindings/go/generated/leancent"
)

type Currency = lc.LeancentCurrency
type TaggedMoney = lc.LeancentTaggedMoney
type Rate = lc.LeancentRate
type RoundingMode = lc.LeancentRoundingMode

func USD() Currency          { return lc.LeancentCurrencyUSD() }
func JPY() Currency          { return lc.LeancentCurrencyJPY() }
func HalfEven() RoundingMode { return lc.LeancentRoundingModeHalfEven() }
func HalfUp() RoundingMode   { return lc.LeancentRoundingModeHalfUp() }

func Usd(amount *big.Int) (TaggedMoney, error)                 { return lc.Usd(amount) }
func Jpy(amount *big.Int) (TaggedMoney, error)                 { return lc.Jpy(amount) }
func MkMoney(c Currency, amount *big.Int) (TaggedMoney, error) { return lc.MkMoney(c, amount) }
func Zero(c Currency) TaggedMoney                              { return lc.Zero(c) }
func Neg(m TaggedMoney) (TaggedMoney, error)                   { return lc.Neg(m) }
func Add(a, b TaggedMoney) (*TaggedMoney, error)               { return lc.AddQ(a, b) }
func Sub(a, b TaggedMoney) (*TaggedMoney, error)               { return lc.SubQ(a, b) }
func Total(c Currency, ms []TaggedMoney) (*TaggedMoney, error) { return lc.TotalQ(c, ms) }
func Div(m TaggedMoney, d *big.Int, mode RoundingMode) (*TaggedMoney, error) {
	return lc.DivQ(m, d, mode)
}
func MulDiv(m TaggedMoney, num, den *big.Int, mode RoundingMode) (*TaggedMoney, error) {
	return lc.MulDivQ(m, num, den, mode)
}
func Split(m TaggedMoney, k *big.Int) (*[]TaggedMoney, error) { return lc.SplitQ(m, k) }
func Allocate(m TaggedMoney, ws []*big.Int) (*[]TaggedMoney, error) {
	return lc.AllocateQ(m, ws)
}
func Percent(m TaggedMoney, r Rate, mode RoundingMode) (TaggedMoney, error) {
	return lc.Percent(m, r, mode)
}
func MkRate(mantissa, exponent *big.Int) (Rate, error) { return lc.MkRate(mantissa, exponent) }
func Format(m TaggedMoney) (string, error)             { return lc.Format(m) }
func CurrencyCode(c Currency) string                   { return lc.CurrencyCode(c) }
func CurrencyDecimals(c Currency) *big.Int             { return lc.CurrencyDecimals(c) }
