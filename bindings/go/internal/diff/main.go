// Command diff is the random differential runner:
// `go run ./internal/diff CASES.json` (see `make test-diff`).
package main

import (
	"encoding/json"
	"fmt"
	"math/big"
	"os"
	"reflect"
	"sort"

	leancent "github.com/conao3/lean-leancent/bindings/go"
)

var ops = []string{"add", "allocate", "currencyCode", "currencyDecimals", "div", "format", "mulDiv", "neg", "percent", "split", "sub", "total", "zero"}

type diffCase struct {
	Op       string      `json:"op"`
	Money    []string    `json:"money"`
	A        []string    `json:"a"`
	B        []string    `json:"b"`
	Weights  []string    `json:"weights"`
	K        string      `json:"k"`
	D        string      `json:"d"`
	Num      string      `json:"num"`
	Den      string      `json:"den"`
	Mantissa string      `json:"mantissa"`
	Exponent string      `json:"exponent"`
	Mode     string      `json:"mode"`
	Currency string      `json:"currency"`
	Items    [][]string  `json:"items"`
	Expected interface{} `json:"expected"`
}

type document struct {
	Seed   string         `json:"seed"`
	PerOp  int            `json:"perOp"`
	Counts map[string]int `json:"counts"`
	Cases  []diffCase     `json:"cases"`
}

func fail(format string, args ...interface{}) {
	fmt.Fprintf(os.Stderr, "Go differential: "+format+"\n", args...)
	os.Exit(1)
}

func bigInt(s string) *big.Int {
	n, ok := new(big.Int).SetString(s, 10)
	if !ok {
		fail("invalid integer %q", s)
	}
	return n
}

func currency(s string) leancent.Currency {
	switch s {
	case "USD":
		return leancent.USD()
	case "JPY":
		return leancent.JPY()
	}
	fail("unknown currency %q", s)
	return leancent.Currency{}
}

func code(c leancent.Currency) string {
	switch c {
	case leancent.USD():
		return "USD"
	case leancent.JPY():
		return "JPY"
	}
	fail("unknown result currency %+v", c)
	return ""
}

func mode(s string) leancent.RoundingMode {
	switch s {
	case "halfUp":
		return leancent.HalfUp()
	case "halfEven":
		return leancent.HalfEven()
	}
	fail("unknown rounding mode %q", s)
	return leancent.RoundingMode{}
}

func must[T any](v T, err error) T {
	if err != nil {
		fail("binding error: %v", err)
	}
	return v
}

func money(pair []string) leancent.TaggedMoney {
	if len(pair) != 2 {
		fail("money must be [currency, amount], got %v", pair)
	}
	return must(leancent.MkMoney(currency(pair[0]), bigInt(pair[1])))
}

func show(m leancent.TaggedMoney) interface{} {
	return []interface{}{code(m.Currency), m.Amount.String()}
}

func showOpt(m *leancent.TaggedMoney) interface{} {
	if m == nil {
		return nil
	}
	return show(*m)
}

func showList(ms *[]leancent.TaggedMoney) interface{} {
	if ms == nil {
		return nil
	}
	out := make([]interface{}, len(*ms))
	for i, m := range *ms {
		out[i] = show(m)
	}
	return out
}

func run(tc diffCase) interface{} {
	switch tc.Op {
	case "add":
		return showOpt(must(leancent.Add(money(tc.A), money(tc.B))))
	case "sub":
		return showOpt(must(leancent.Sub(money(tc.A), money(tc.B))))
	case "allocate":
		ws := make([]*big.Int, len(tc.Weights))
		for i, w := range tc.Weights {
			ws[i] = bigInt(w)
		}
		return showList(must(leancent.Allocate(money(tc.Money), ws)))
	case "split":
		return showList(must(leancent.Split(money(tc.Money), bigInt(tc.K))))
	case "div":
		return showOpt(must(leancent.Div(money(tc.Money), bigInt(tc.D), mode(tc.Mode))))
	case "mulDiv":
		return showOpt(must(leancent.MulDiv(money(tc.Money), bigInt(tc.Num), bigInt(tc.Den), mode(tc.Mode))))
	case "percent":
		rate := must(leancent.MkRate(bigInt(tc.Mantissa), bigInt(tc.Exponent)))
		return show(must(leancent.Percent(money(tc.Money), rate, mode(tc.Mode))))
	case "total":
		items := make([]leancent.TaggedMoney, len(tc.Items))
		for i, it := range tc.Items {
			items[i] = money(it)
		}
		return showOpt(must(leancent.Total(currency(tc.Currency), items)))
	case "format":
		return must(leancent.Format(money(tc.Money)))
	case "neg":
		return show(must(leancent.Neg(money(tc.Money))))
	case "zero":
		return show(leancent.Zero(currency(tc.Currency)))
	case "currencyCode":
		return leancent.CurrencyCode(currency(tc.Currency))
	case "currencyDecimals":
		return leancent.CurrencyDecimals(currency(tc.Currency)).String()
	}
	fail("unknown operation %q", tc.Op)
	return nil
}

// normalize round-trips a value through JSON so it compares with the decoded expectation.
func normalize(v interface{}) interface{} {
	raw, err := json.Marshal(v)
	if err != nil {
		fail("marshal: %v", err)
	}
	var out interface{}
	if err := json.Unmarshal(raw, &out); err != nil {
		fail("unmarshal: %v", err)
	}
	return out
}

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintln(os.Stderr, "usage: go run ./internal/diff CASES.json")
		os.Exit(2)
	}
	raw, err := os.ReadFile(os.Args[1])
	if err != nil {
		fail("read: %v", err)
	}
	var doc document
	if err := json.Unmarshal(raw, &doc); err != nil {
		fail("decode: %v", err)
	}
	keys := make([]string, 0, len(doc.Counts))
	for k := range doc.Counts {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	if !reflect.DeepEqual(keys, ops) {
		fail("unexpected operations %v", keys)
	}
	seen := make(map[string]int, len(ops))
	for _, tc := range doc.Cases {
		if _, ok := doc.Counts[tc.Op]; !ok {
			fail("unknown operation %q", tc.Op)
		}
		seen[tc.Op]++
	}
	for _, op := range ops {
		if doc.Counts[op] != doc.PerOp || seen[op] != doc.PerOp {
			fail("count mismatch for %s: declared %d, found %d", op, doc.Counts[op], seen[op])
		}
	}
	if len(doc.Cases) == 0 || len(doc.Cases) != len(ops)*doc.PerOp {
		fail("case count %d does not match %d x %d", len(doc.Cases), len(ops), doc.PerOp)
	}
	mismatches := 0
	for i, tc := range doc.Cases {
		got := normalize(run(tc))
		if !reflect.DeepEqual(got, tc.Expected) {
			mismatches++
			if mismatches <= 10 {
				fmt.Fprintf(os.Stderr, "case %d (%s): expected %v, got %v\n", i, tc.Op, tc.Expected, got)
			}
		}
	}
	if mismatches > 0 {
		fail("%d/%d cases differ from Lean", mismatches, len(doc.Cases))
	}
	fmt.Printf("Go: %d/%d differential cases match Lean (seed %s, %d operations x %d)\n",
		len(doc.Cases), len(doc.Cases), doc.Seed, len(ops), doc.PerOp)
}
