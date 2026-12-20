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

	leancents "github.com/conao3/lean-leancents/bindings/go"
)

var ops = []string{"add", "allocate", "div", "format", "mulDiv", "percent", "split", "sub", "total"}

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

func currency(s string) leancents.Currency {
	switch s {
	case "USD":
		return leancents.USD()
	case "JPY":
		return leancents.JPY()
	}
	fail("unknown currency %q", s)
	return leancents.Currency{}
}

func code(c leancents.Currency) string {
	switch c {
	case leancents.USD():
		return "USD"
	case leancents.JPY():
		return "JPY"
	}
	fail("unknown result currency %+v", c)
	return ""
}

func mode(s string) leancents.RoundingMode {
	switch s {
	case "halfUp":
		return leancents.HalfUp()
	case "halfEven":
		return leancents.HalfEven()
	}
	fail("unknown rounding mode %q", s)
	return leancents.RoundingMode{}
}

func must[T any](v T, err error) T {
	if err != nil {
		fail("binding error: %v", err)
	}
	return v
}

func money(pair []string) leancents.TaggedMoney {
	if len(pair) != 2 {
		fail("money must be [currency, amount], got %v", pair)
	}
	return must(leancents.MkMoney(currency(pair[0]), bigInt(pair[1])))
}

func show(m leancents.TaggedMoney) interface{} {
	return []interface{}{code(m.Currency), m.Amount.String()}
}

func showOpt(m *leancents.TaggedMoney) interface{} {
	if m == nil {
		return nil
	}
	return show(*m)
}

func showList(ms *[]leancents.TaggedMoney) interface{} {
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
		return showOpt(must(leancents.Add(money(tc.A), money(tc.B))))
	case "sub":
		return showOpt(must(leancents.Sub(money(tc.A), money(tc.B))))
	case "allocate":
		ws := make([]*big.Int, len(tc.Weights))
		for i, w := range tc.Weights {
			ws[i] = bigInt(w)
		}
		return showList(must(leancents.Allocate(money(tc.Money), ws)))
	case "split":
		return showList(must(leancents.Split(money(tc.Money), bigInt(tc.K))))
	case "div":
		return showOpt(must(leancents.Div(money(tc.Money), bigInt(tc.D), mode(tc.Mode))))
	case "mulDiv":
		return showOpt(must(leancents.MulDiv(money(tc.Money), bigInt(tc.Num), bigInt(tc.Den), mode(tc.Mode))))
	case "percent":
		rate := must(leancents.MkRate(bigInt(tc.Mantissa), bigInt(tc.Exponent)))
		return show(must(leancents.Percent(money(tc.Money), rate, mode(tc.Mode))))
	case "total":
		items := make([]leancents.TaggedMoney, len(tc.Items))
		for i, it := range tc.Items {
			items[i] = money(it)
		}
		return showOpt(must(leancents.Total(currency(tc.Currency), items)))
	case "format":
		return must(leancents.Format(money(tc.Money)))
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
