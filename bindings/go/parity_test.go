package leancent_test

import (
	"bytes"
	"encoding/json"
	"fmt"
	"math/big"
	"os"
	"path/filepath"
	"testing"

	leancent "github.com/conao3/lean-leancent/bindings/go"
)

type fixtures struct {
	Allocate []struct {
		Name     string    `json:"name"`
		Currency string    `json:"currency"`
		Amount   string    `json:"amount"`
		Weights  []string  `json:"weights"`
		Expected *[]string `json:"expected"`
	} `json:"allocate"`
	Split []struct {
		Name     string    `json:"name"`
		Currency string    `json:"currency"`
		Amount   string    `json:"amount"`
		K        string    `json:"k"`
		Expected *[]string `json:"expected"`
	} `json:"split"`
	Div []struct {
		Name     string  `json:"name"`
		Currency string  `json:"currency"`
		Amount   string  `json:"amount"`
		D        string  `json:"d"`
		Mode     string  `json:"mode"`
		Expected *string `json:"expected"`
	} `json:"div"`
	MulDiv []struct {
		Name     string  `json:"name"`
		Currency string  `json:"currency"`
		Amount   string  `json:"amount"`
		Num      string  `json:"num"`
		Den      string  `json:"den"`
		Mode     string  `json:"mode"`
		Expected *string `json:"expected"`
	} `json:"mulDiv"`
	Percent []struct {
		Name     string `json:"name"`
		Currency string `json:"currency"`
		Amount   string `json:"amount"`
		Mantissa string `json:"mantissa"`
		Exponent string `json:"exponent"`
		Mode     string `json:"mode"`
		Expected string `json:"expected"`
	} `json:"percent"`
	Arithmetic []struct {
		Op       string     `json:"op"`
		A        [2]string  `json:"a"`
		B        [2]string  `json:"b"`
		Expected *[2]string `json:"expected"`
	} `json:"arithmetic"`
	Total []struct {
		Currency string      `json:"currency"`
		Items    [][2]string `json:"items"`
		Expected *string     `json:"expected"`
	} `json:"total"`
	Format []struct {
		Currency string `json:"currency"`
		Amount   string `json:"amount"`
		Expected string `json:"expected"`
	} `json:"format"`
}

func loadFixtures(t *testing.T) fixtures {
	t.Helper()
	raw, err := os.ReadFile(filepath.Join("..", "parity-cases.json"))
	if err != nil {
		t.Fatalf("read parity-cases.json: %v", err)
	}
	var f fixtures
	dec := json.NewDecoder(bytes.NewReader(raw))
	dec.DisallowUnknownFields()
	if err := dec.Decode(&f); err != nil {
		t.Fatalf("decode parity-cases.json: %v", err)
	}
	if len(f.Allocate) != 14 || len(f.Split) != 5 || len(f.Div) != 12 || len(f.MulDiv) != 14 ||
		len(f.Percent) != 13 || len(f.Arithmetic) != 6 || len(f.Total) != 5 || len(f.Format) != 12 {
		t.Fatalf("parity-cases.json category count mismatch")
	}
	checkUnique := func(cat string, names []string) {
		seen := make(map[string]struct{}, len(names))
		for _, name := range names {
			if _, ok := seen[name]; ok {
				t.Fatalf("duplicate case %q in category %s", name, cat)
			}
			seen[name] = struct{}{}
		}
	}
	{
		ns := make([]string, len(f.Allocate))
		for i, c := range f.Allocate {
			ns[i] = c.Name
		}
		checkUnique("allocate", ns)
	}
	{
		ns := make([]string, len(f.Split))
		for i, c := range f.Split {
			ns[i] = c.Name
		}
		checkUnique("split", ns)
	}
	{
		ns := make([]string, len(f.Div))
		for i, c := range f.Div {
			ns[i] = c.Name
		}
		checkUnique("div", ns)
	}
	{
		ns := make([]string, len(f.MulDiv))
		for i, c := range f.MulDiv {
			ns[i] = c.Name
		}
		checkUnique("mulDiv", ns)
	}
	{
		ns := make([]string, len(f.Percent))
		for i, c := range f.Percent {
			ns[i] = c.Name
		}
		checkUnique("percent", ns)
	}
	{
		ns := make([]string, len(f.Arithmetic))
		for i, c := range f.Arithmetic {
			ns[i] = fmt.Sprintf("%s:%v:%v", c.Op, c.A, c.B)
		}
		checkUnique("arithmetic", ns)
	}
	{
		ns := make([]string, len(f.Total))
		for i, c := range f.Total {
			ns[i] = fmt.Sprintf("%s:%v", c.Currency, c.Items)
		}
		checkUnique("total", ns)
	}
	{
		ns := make([]string, len(f.Format))
		for i, c := range f.Format {
			ns[i] = fmt.Sprintf("%s:%s", c.Currency, c.Amount)
		}
		checkUnique("format", ns)
	}
	return f
}

func mustBigInt(t *testing.T, s string) *big.Int {
	t.Helper()
	n, ok := new(big.Int).SetString(s, 10)
	if !ok {
		t.Fatalf("invalid bigint %q", s)
	}
	return n
}

func assertMoneyEq(t *testing.T, got, want leancent.TaggedMoney) {
	t.Helper()
	if got.Currency != want.Currency || got.Amount.Cmp(want.Amount) != 0 {
		t.Fatalf("got (%v, %s), want (%v, %s)", got.Currency, got.Amount, want.Currency, want.Amount)
	}
}

func parseCurrency(t *testing.T, s string) leancent.Currency {
	t.Helper()
	switch s {
	case "USD":
		return leancent.USD()
	case "JPY":
		return leancent.JPY()
	default:
		t.Fatalf("unexpected currency %q", s)
		return leancent.Currency{}
	}
}

func parseMode(t *testing.T, s string) leancent.RoundingMode {
	t.Helper()
	switch s {
	case "halfEven":
		return leancent.HalfEven()
	case "halfUp":
		return leancent.HalfUp()
	default:
		t.Fatalf("unexpected mode %q", s)
		return leancent.RoundingMode{}
	}
}

func TestConstructorsAndCurrencyQueries(t *testing.T) {
	if got := leancent.CurrencyCode(leancent.USD()); got != "USD" {
		t.Fatalf("CurrencyCode(USD)=%q", got)
	}
	if got := leancent.CurrencyCode(leancent.JPY()); got != "JPY" {
		t.Fatalf("CurrencyCode(JPY)=%q", got)
	}
	if got := leancent.CurrencyDecimals(leancent.USD()); got.Cmp(big.NewInt(2)) != 0 {
		t.Fatalf("CurrencyDecimals(USD)=%s", got)
	}
	if got := leancent.CurrencyDecimals(leancent.JPY()); got.Cmp(big.NewInt(0)) != 0 {
		t.Fatalf("CurrencyDecimals(JPY)=%s", got)
	}
	u0, err := leancent.Usd(big.NewInt(0))
	if err != nil {
		t.Fatal(err)
	}
	assertMoneyEq(t, leancent.Zero(leancent.USD()), u0)
	j0, err := leancent.Jpy(big.NewInt(0))
	if err != nil {
		t.Fatal(err)
	}
	assertMoneyEq(t, leancent.Zero(leancent.JPY()), j0)

	u1234, err := leancent.Usd(big.NewInt(1234))
	if err != nil {
		t.Fatal(err)
	}
	m1234, err := leancent.MkMoney(leancent.USD(), big.NewInt(1234))
	if err != nil {
		t.Fatal(err)
	}
	assertMoneyEq(t, m1234, u1234)
	n1234, err := leancent.Neg(u1234)
	if err != nil {
		t.Fatal(err)
	}
	uNeg, _ := leancent.Usd(big.NewInt(-1234))
	assertMoneyEq(t, n1234, uNeg)
}

func TestParityAllocate(t *testing.T) {
	for _, tc := range loadFixtures(t).Allocate {
		t.Run(tc.Name, func(t *testing.T) {
			cur := parseCurrency(t, tc.Currency)
			m, err := leancent.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			ws := make([]*big.Int, len(tc.Weights))
			for i, w := range tc.Weights {
				ws[i] = mustBigInt(t, w)
			}
			res, err := leancent.Allocate(m, ws)
			if err != nil {
				t.Fatalf("Allocate: %v", err)
			}
			if tc.Expected == nil {
				if res != nil {
					t.Fatalf("expected nil, got %+v", *res)
				}
				return
			}
			if res == nil {
				t.Fatalf("expected %v, got nil", *tc.Expected)
			}
			parts := *res
			if len(parts) != len(*tc.Expected) {
				t.Fatalf("len=%d, want %d", len(parts), len(*tc.Expected))
			}
			for i, want := range *tc.Expected {
				if got := parts[i].Amount.String(); got != want {
					t.Fatalf("part[%d]=%s, want %s", i, got, want)
				}
				if parts[i].Currency != cur {
					t.Fatalf("part[%d] currency mismatch", i)
				}
			}
		})
	}
}

func TestParitySplit(t *testing.T) {
	for _, tc := range loadFixtures(t).Split {
		t.Run(tc.Name, func(t *testing.T) {
			cur := parseCurrency(t, tc.Currency)
			m, err := leancent.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			res, err := leancent.Split(m, mustBigInt(t, tc.K))
			if err != nil {
				t.Fatalf("Split: %v", err)
			}
			if tc.Expected == nil {
				if res != nil {
					t.Fatalf("expected nil, got %+v", *res)
				}
				return
			}
			if res == nil {
				t.Fatalf("expected %v, got nil", *tc.Expected)
			}
			parts := *res
			if len(parts) != len(*tc.Expected) {
				t.Fatalf("len=%d, want %d", len(parts), len(*tc.Expected))
			}
			for i, want := range *tc.Expected {
				if parts[i].Currency != cur {
					t.Fatalf("part[%d].Currency=%v, want %v", i, parts[i].Currency, cur)
				}
				if got := parts[i].Amount.String(); got != want {
					t.Fatalf("part[%d]=%s, want %s", i, got, want)
				}
			}
		})
	}
}

func TestParityDiv(t *testing.T) {
	for _, tc := range loadFixtures(t).Div {
		t.Run(tc.Name, func(t *testing.T) {
			cur := parseCurrency(t, tc.Currency)
			m, err := leancent.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			res, err := leancent.Div(m, mustBigInt(t, tc.D), parseMode(t, tc.Mode))
			if err != nil {
				t.Fatalf("Div: %v", err)
			}
			if tc.Expected == nil {
				if res != nil {
					t.Fatalf("expected nil, got %+v", *res)
				}
				return
			}
			if res == nil || res.Currency != cur || res.Amount.String() != *tc.Expected {
				t.Fatalf("got %+v, want (%v, %s)", res, cur, *tc.Expected)
			}
		})
	}
}

func TestParityMulDiv(t *testing.T) {
	for _, tc := range loadFixtures(t).MulDiv {
		t.Run(tc.Name, func(t *testing.T) {
			cur := parseCurrency(t, tc.Currency)
			m, err := leancent.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			res, err := leancent.MulDiv(m, mustBigInt(t, tc.Num), mustBigInt(t, tc.Den), parseMode(t, tc.Mode))
			if err != nil {
				t.Fatalf("MulDiv: %v", err)
			}
			if tc.Expected == nil {
				if res != nil {
					t.Fatalf("expected nil, got %+v", *res)
				}
				return
			}
			if res == nil || res.Currency != cur || res.Amount.String() != *tc.Expected {
				t.Fatalf("got %+v, want (%v, %s)", res, cur, *tc.Expected)
			}
		})
	}
}

func TestParityPercent(t *testing.T) {
	for _, tc := range loadFixtures(t).Percent {
		t.Run(tc.Name, func(t *testing.T) {
			cur := parseCurrency(t, tc.Currency)
			m, err := leancent.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			r, err := leancent.MkRate(mustBigInt(t, tc.Mantissa), mustBigInt(t, tc.Exponent))
			if err != nil {
				t.Fatalf("MkRate: %v", err)
			}
			res, err := leancent.Percent(m, r, parseMode(t, tc.Mode))
			if err != nil {
				t.Fatalf("Percent: %v", err)
			}
			if res.Currency != cur || res.Amount.String() != tc.Expected {
				t.Fatalf("got %+v, want (%v, %s)", res, cur, tc.Expected)
			}
		})
	}
}

func TestParityArithmeticAndTotalAndFormat(t *testing.T) {
	f := loadFixtures(t)
	for _, tc := range f.Arithmetic {
		a, err := leancent.MkMoney(parseCurrency(t, tc.A[0]), mustBigInt(t, tc.A[1]))
		if err != nil {
			t.Fatalf("MkMoney: %v", err)
		}
		b, err := leancent.MkMoney(parseCurrency(t, tc.B[0]), mustBigInt(t, tc.B[1]))
		if err != nil {
			t.Fatalf("MkMoney: %v", err)
		}
		var res *leancent.TaggedMoney
		if tc.Op == "add" {
			res, err = leancent.Add(a, b)
		} else {
			res, err = leancent.Sub(a, b)
		}
		if err != nil {
			t.Fatalf("%s: %v", tc.Op, err)
		}
		if tc.Expected == nil {
			if res != nil {
				t.Fatalf("expected nil, got %+v", *res)
			}
		} else if res == nil || res.Currency != parseCurrency(t, tc.Expected[0]) || res.Amount.String() != tc.Expected[1] {
			t.Fatalf("got %+v, want %v", res, *tc.Expected)
		}
	}

	for _, tc := range f.Total {
		cur := parseCurrency(t, tc.Currency)
		items := make([]leancent.TaggedMoney, len(tc.Items))
		for i, it := range tc.Items {
			m, err := leancent.MkMoney(parseCurrency(t, it[0]), mustBigInt(t, it[1]))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			items[i] = m
		}
		res, err := leancent.Total(cur, items)
		if err != nil {
			t.Fatalf("Total: %v", err)
		}
		if tc.Expected == nil {
			if res != nil {
				t.Fatalf("expected nil, got %+v", *res)
			}
		} else if res == nil || res.Currency != cur || res.Amount.String() != *tc.Expected {
			t.Fatalf("got %+v, want (%v, %s)", res, cur, *tc.Expected)
		}
	}

	for _, tc := range f.Format {
		m, err := leancent.MkMoney(parseCurrency(t, tc.Currency), mustBigInt(t, tc.Amount))
		if err != nil {
			t.Fatalf("MkMoney: %v", err)
		}
		got, err := leancent.Format(m)
		if err != nil {
			t.Fatalf("Format: %v", err)
		}
		if got != tc.Expected {
			t.Fatalf("Format(%s %s)=%q, want %q", tc.Currency, tc.Amount, got, tc.Expected)
		}
	}
}

func TestCompositionalInvariants(t *testing.T) {
	u0, _ := leancent.Usd(big.NewInt(0))
	u100, _ := leancent.Usd(big.NewInt(10000))
	uNeg, _ := leancent.Usd(big.NewInt(-99999))
	jPos, _ := leancent.Jpy(big.NewInt(1234567))
	jBig, _ := leancent.Jpy(mustBigInt(t, "-100000000000000000000007"))
	samples := []leancent.TaggedMoney{u0, u100, uNeg, jPos, jBig}

	for _, m := range samples {
		c := m.Currency
		nm, err := leancent.Neg(m)
		if err != nil {
			t.Fatal(err)
		}
		sumZero, err := leancent.Add(m, nm)
		if err != nil || sumZero == nil {
			t.Fatalf("Add(m, Neg(m)): %v", err)
		}
		assertMoneyEq(t, *sumZero, leancent.Zero(c))

		diffZero, err := leancent.Sub(m, m)
		if err != nil || diffZero == nil {
			t.Fatalf("Sub(m, m): %v", err)
		}
		assertMoneyEq(t, *diffZero, leancent.Zero(c))

		nnm, err := leancent.Neg(nm)
		if err != nil {
			t.Fatal(err)
		}
		assertMoneyEq(t, nnm, m)

		parts, err := leancent.Split(m, big.NewInt(7))
		if err != nil || parts == nil {
			t.Fatalf("Split: %v", err)
		}
		totSplit, err := leancent.Total(c, *parts)
		if err != nil || totSplit == nil {
			t.Fatalf("Total(Split): %v", err)
		}
		assertMoneyEq(t, *totSplit, m)

		shares, err := leancent.Allocate(m, []*big.Int{big.NewInt(3), big.NewInt(0), big.NewInt(5), big.NewInt(2)})
		if err != nil || shares == nil {
			t.Fatalf("Allocate: %v", err)
		}
		totAlloc, err := leancent.Total(c, *shares)
		if err != nil || totAlloc == nil {
			t.Fatalf("Total(Allocate): %v", err)
		}
		assertMoneyEq(t, *totAlloc, m)

		r1, _ := leancent.MkRate(big.NewInt(85), big.NewInt(1))
		r2, _ := leancent.MkRate(big.NewInt(850), big.NewInt(2))
		for _, mode := range []leancent.RoundingMode{leancent.HalfEven(), leancent.HalfUp()} {
			p1, err := leancent.Percent(m, r1, mode)
			if err != nil {
				t.Fatal(err)
			}
			p2, err := leancent.Percent(m, r2, mode)
			if err != nil {
				t.Fatal(err)
			}
			md, err := leancent.MulDiv(m, big.NewInt(85), big.NewInt(1000), mode)
			if err != nil || md == nil {
				t.Fatalf("MulDiv: %v", err)
			}
			assertMoneyEq(t, p1, p2)
			assertMoneyEq(t, p1, *md)
		}
	}
}

func TestLarge4096StackSafe(t *testing.T) {
	const n = 4096
	items := make([]leancent.TaggedMoney, n)
	var expectedSum int64
	for i := 0; i < n; i++ {
		sign := int64(1)
		if i%3 == 0 {
			sign = -1
		}
		v := sign * int64(i+1)
		expectedSum += v
		m, err := leancent.Usd(big.NewInt(v))
		if err != nil {
			t.Fatalf("Usd: %v", err)
		}
		items[i] = m
	}
	res, err := leancent.Total(leancent.USD(), items)
	if err != nil || res == nil {
		t.Fatalf("Total(4096): res=%v err=%v", res, err)
	}
	if res.Currency != leancent.USD() || res.Amount.Int64() != expectedSum {
		t.Fatalf("Total(4096) got %+v, want USD %d", *res, expectedSum)
	}

	lateMismatch := append([]leancent.TaggedMoney(nil), items...)
	jpyOne, err := leancent.Jpy(big.NewInt(1))
	if err != nil {
		t.Fatalf("Jpy: %v", err)
	}
	lateMismatch[n-1] = jpyOne
	resBad, err := leancent.Total(leancent.USD(), lateMismatch)
	if err != nil || resBad != nil {
		t.Fatalf("Total(4096 late mismatch): res=%v err=%v", resBad, err)
	}

	wsInt := make([]int64, n)
	ws := make([]*big.Int, n)
	var totalW int64
	for i := 0; i < n; i++ {
		if i%7 == 0 {
			wsInt[i] = 0
		} else {
			wsInt[i] = int64(i%5 + 1)
		}
		totalW += wsInt[i]
		ws[i] = big.NewInt(wsInt[i])
	}
	negM, err := leancent.Usd(big.NewInt(-100000))
	if err != nil {
		t.Fatalf("Usd(-100000): %v", err)
	}
	shares, err := leancent.Allocate(negM, ws)
	if err != nil || shares == nil || len(*shares) != n {
		t.Fatalf("Allocate(4096): shares=%v err=%v", shares, err)
	}
	rem := totalW
	for i, s := range *shares {
		remNext := rem - wsInt[i]
		exp := -((100000*rem)/totalW - (100000*remNext)/totalW)
		if s.Currency != leancent.USD() || s.Amount.Int64() != exp {
			t.Fatalf("Allocate(4096)[%d] got %+v, want USD %d", i, s, exp)
		}
		rem = remNext
	}
	allocTot, err := leancent.Total(leancent.USD(), *shares)
	if err != nil || allocTot == nil || allocTot.Amount.Int64() != -100000 {
		t.Fatalf("Allocate(4096) total: %v err=%v", allocTot, err)
	}

	parts, err := leancent.Split(negM, big.NewInt(n))
	if err != nil || parts == nil || len(*parts) != n {
		t.Fatalf("Split(4096): parts=%v err=%v", parts, err)
	}
	q := -(int64(100000) / int64(n))
	r := 100000 % n
	for i, p := range *parts {
		exp := q
		if i < r {
			exp = q - 1
		}
		if p.Currency != leancent.USD() || p.Amount.Int64() != exp {
			t.Fatalf("Split(4096)[%d] got %+v, want USD %d", i, p, exp)
		}
	}
	splitTot, err := leancent.Total(leancent.USD(), *parts)
	if err != nil || splitTot == nil || splitTot.Amount.Int64() != -100000 {
		t.Fatalf("Split(4096) total: %v err=%v", splitTot, err)
	}
}

func TestBoundaryChecks(t *testing.T) {
	u, err := leancent.Usd(big.NewInt(100))
	if err != nil {
		t.Fatalf("Usd: %v", err)
	}
	if _, err := leancent.Usd(nil); err == nil {
		t.Fatal("expected error for nil *big.Int in Usd")
	}
	if _, err := leancent.Jpy(nil); err == nil {
		t.Fatal("expected error for nil *big.Int in Jpy")
	}
	if _, err := leancent.MkMoney(leancent.USD(), nil); err == nil {
		t.Fatal("expected error for nil *big.Int in MkMoney")
	}
	if _, err := leancent.Format(leancent.TaggedMoney{}); err == nil {
		t.Fatal("expected error for zero-value TaggedMoney in Format")
	}
	if _, err := leancent.Neg(leancent.TaggedMoney{}); err == nil {
		t.Fatal("expected error for zero-value TaggedMoney in Neg")
	}
	if _, err := leancent.Percent(u, leancent.Rate{}, leancent.HalfEven()); err == nil {
		t.Fatal("expected error for zero-value Rate in Percent")
	}
	if _, err := leancent.Allocate(u, []*big.Int{nil}); err == nil {
		t.Fatal("expected error for nil element in Allocate weights")
	}
	if _, err := leancent.Split(u, nil); err == nil {
		t.Fatal("expected error for nil divisor in Split")
	}
	if _, err := leancent.Split(u, big.NewInt(-1)); err == nil {
		t.Fatal("expected error for negative Nat divisor in Split")
	}
	if _, err := leancent.Allocate(u, []*big.Int{big.NewInt(-1), big.NewInt(2)}); err == nil {
		t.Fatal("expected error for negative Nat weight in Allocate")
	}
	if _, err := leancent.MkRate(big.NewInt(-1), big.NewInt(2)); err == nil {
		t.Fatal("expected error for negative Nat mantissa in MkRate")
	}
	if _, err := leancent.MkRate(big.NewInt(825), nil); err == nil {
		t.Fatal("expected error for nil exponent in MkRate")
	}
	j, err := leancent.Jpy(big.NewInt(100))
	if err != nil {
		t.Fatalf("Jpy: %v", err)
	}
	sum, err := leancent.Add(u, j)
	if err != nil || sum != nil {
		t.Fatalf("expected (nil, nil) for USD+JPY, got (%v, %v)", sum, err)
	}
	if _, err := leancent.MulDiv(u, big.NewInt(-1), big.NewInt(31), leancent.HalfEven()); err == nil {
		t.Fatal("expected error for negative Nat numerator in MulDiv")
	}
	if _, err := leancent.MulDiv(u, big.NewInt(17), big.NewInt(-1), leancent.HalfEven()); err == nil {
		t.Fatal("expected error for negative Nat denominator in MulDiv")
	}
}

func TestProrationDiffersFromDailyRounding(t *testing.T) {
	m, err := leancent.Usd(big.NewInt(10000))
	if err != nil {
		t.Fatalf("Usd: %v", err)
	}
	prorated, err := leancent.MulDiv(m, big.NewInt(17), big.NewInt(31), leancent.HalfEven())
	if err != nil || prorated == nil {
		t.Fatalf("MulDiv: res=%v err=%v", prorated, err)
	}
	daily, err := leancent.Div(m, big.NewInt(31), leancent.HalfEven())
	if err != nil || daily == nil {
		t.Fatalf("Div: res=%v err=%v", daily, err)
	}
	if prorated.Currency != leancent.USD() || prorated.Amount.String() != "5484" {
		t.Fatalf("got %+v, want USD 5484", prorated)
	}
	dailyFirst := new(big.Int).Mul(daily.Amount, big.NewInt(17))
	if dailyFirst.String() != "5491" {
		t.Fatalf("dailyFirst=%s, want 5491", dailyFirst.String())
	}
	if prorated.Amount.Cmp(dailyFirst) == 0 {
		t.Fatal("expected single-round proration to differ from daily-first rounding")
	}
}
