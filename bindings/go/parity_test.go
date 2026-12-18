package leancents_test

import (
	"bytes"
	"encoding/json"
	"math/big"
	"os"
	"path/filepath"
	"testing"

	lc "github.com/conao3/lean-leancents/bindings/go/generated/leancents"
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
		Op       string    `json:"op"`
		A        [2]string `json:"a"`
		B        [2]string `json:"b"`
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
	if len(f.Allocate) != 12 || len(f.Split) != 5 || len(f.Div) != 7 || len(f.MulDiv) != 14 ||
		len(f.Percent) != 8 || len(f.Arithmetic) != 4 || len(f.Total) != 2 || len(f.Format) != 4 {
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

func parseCurrency(t *testing.T, s string) lc.LeanCentsCurrency {
	t.Helper()
	switch s {
	case "USD":
		return lc.LeanCentsCurrencyUSD()
	case "JPY":
		return lc.LeanCentsCurrencyJPY()
	default:
		t.Fatalf("unexpected currency %q", s)
		return lc.LeanCentsCurrency{}
	}
}

func parseMode(t *testing.T, s string) lc.LeanCentsRoundingMode {
	t.Helper()
	switch s {
	case "halfEven":
		return lc.LeanCentsRoundingModeHalfEven()
	case "halfUp":
		return lc.LeanCentsRoundingModeHalfUp()
	default:
		t.Fatalf("unexpected mode %q", s)
		return lc.LeanCentsRoundingMode{}
	}
}

func TestParityAllocate(t *testing.T) {
	for _, tc := range loadFixtures(t).Allocate {
		t.Run(tc.Name, func(t *testing.T) {
			cur := parseCurrency(t, tc.Currency)
			m, err := lc.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			ws := make([]*big.Int, len(tc.Weights))
			for i, w := range tc.Weights {
				ws[i] = mustBigInt(t, w)
			}
			res, err := lc.AllocateQ(m, ws)
			if err != nil {
				t.Fatalf("AllocateQ: %v", err)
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
			m, err := lc.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			res, err := lc.SplitQ(m, mustBigInt(t, tc.K))
			if err != nil {
				t.Fatalf("SplitQ: %v", err)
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
			m, err := lc.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			res, err := lc.DivQ(m, mustBigInt(t, tc.D), parseMode(t, tc.Mode))
			if err != nil {
				t.Fatalf("DivQ: %v", err)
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
			m, err := lc.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			res, err := lc.MulDivQ(m, mustBigInt(t, tc.Num), mustBigInt(t, tc.Den), parseMode(t, tc.Mode))
			if err != nil {
				t.Fatalf("MulDivQ: %v", err)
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
			m, err := lc.MkMoney(cur, mustBigInt(t, tc.Amount))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			r, err := lc.MkRate(mustBigInt(t, tc.Mantissa), mustBigInt(t, tc.Exponent))
			if err != nil {
				t.Fatalf("MkRate: %v", err)
			}
			res, err := lc.Percent(m, r, parseMode(t, tc.Mode))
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
		a, err := lc.MkMoney(parseCurrency(t, tc.A[0]), mustBigInt(t, tc.A[1]))
		if err != nil {
			t.Fatalf("MkMoney: %v", err)
		}
		b, err := lc.MkMoney(parseCurrency(t, tc.B[0]), mustBigInt(t, tc.B[1]))
		if err != nil {
			t.Fatalf("MkMoney: %v", err)
		}
		var res *lc.LeanCentsTaggedMoney
		if tc.Op == "add" {
			res, err = lc.AddQ(a, b)
		} else {
			res, err = lc.SubQ(a, b)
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
		items := make([]lc.LeanCentsTaggedMoney, len(tc.Items))
		for i, it := range tc.Items {
			m, err := lc.MkMoney(parseCurrency(t, it[0]), mustBigInt(t, it[1]))
			if err != nil {
				t.Fatalf("MkMoney: %v", err)
			}
			items[i] = m
		}
		res, err := lc.TotalQ(cur, items)
		if err != nil {
			t.Fatalf("TotalQ: %v", err)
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
		m, err := lc.MkMoney(parseCurrency(t, tc.Currency), mustBigInt(t, tc.Amount))
		if err != nil {
			t.Fatalf("MkMoney: %v", err)
		}
		got, err := lc.Format(m)
		if err != nil {
			t.Fatalf("Format: %v", err)
		}
		if got != tc.Expected {
			t.Fatalf("Format(%s %s)=%q, want %q", tc.Currency, tc.Amount, got, tc.Expected)
		}
	}
}

func TestLarge4096StackSafe(t *testing.T) {
	const n = 4096
	items := make([]lc.LeanCentsTaggedMoney, n)
	var expectedSum int64
	for i := 0; i < n; i++ {
		sign := int64(1)
		if i%3 == 0 {
			sign = -1
		}
		v := sign * int64(i+1)
		expectedSum += v
		m, err := lc.Usd(big.NewInt(v))
		if err != nil {
			t.Fatalf("Usd: %v", err)
		}
		items[i] = m
	}
	res, err := lc.TotalQ(lc.LeanCentsCurrencyUSD(), items)
	if err != nil || res == nil {
		t.Fatalf("TotalQ(4096): res=%v err=%v", res, err)
	}
	if res.Currency != lc.LeanCentsCurrencyUSD() || res.Amount.Int64() != expectedSum {
		t.Fatalf("TotalQ(4096) got %+v, want USD %d", *res, expectedSum)
	}

	lateMismatch := append([]lc.LeanCentsTaggedMoney(nil), items...)
	jpyOne, err := lc.Jpy(big.NewInt(1))
	if err != nil {
		t.Fatalf("Jpy: %v", err)
	}
	lateMismatch[n-1] = jpyOne
	resBad, err := lc.TotalQ(lc.LeanCentsCurrencyUSD(), lateMismatch)
	if err != nil || resBad != nil {
		t.Fatalf("TotalQ(4096 late mismatch): res=%v err=%v", resBad, err)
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
	neg, err := lc.Usd(big.NewInt(-100000))
	if err != nil {
		t.Fatalf("Usd(-100000): %v", err)
	}
	shares, err := lc.AllocateQ(neg, ws)
	if err != nil || shares == nil || len(*shares) != n {
		t.Fatalf("AllocateQ(4096): shares=%v err=%v", shares, err)
	}
	rem := totalW
	for i, s := range *shares {
		remNext := rem - wsInt[i]
		exp := -((100000*rem)/totalW - (100000*remNext)/totalW)
		if s.Currency != lc.LeanCentsCurrencyUSD() || s.Amount.Int64() != exp {
			t.Fatalf("AllocateQ(4096)[%d] got %+v, want USD %d", i, s, exp)
		}
		rem = remNext
	}
	allocTot, err := lc.TotalQ(lc.LeanCentsCurrencyUSD(), *shares)
	if err != nil || allocTot == nil || allocTot.Amount.Int64() != -100000 {
		t.Fatalf("AllocateQ(4096) total: %v err=%v", allocTot, err)
	}

	parts, err := lc.SplitQ(neg, big.NewInt(n))
	if err != nil || parts == nil || len(*parts) != n {
		t.Fatalf("SplitQ(4096): parts=%v err=%v", parts, err)
	}
	q := -(int64(100000) / int64(n))
	r := 100000 % n
	for i, p := range *parts {
		exp := q
		if i < r {
			exp = q - 1
		}
		if p.Currency != lc.LeanCentsCurrencyUSD() || p.Amount.Int64() != exp {
			t.Fatalf("SplitQ(4096)[%d] got %+v, want USD %d", i, p, exp)
		}
	}
	splitTot, err := lc.TotalQ(lc.LeanCentsCurrencyUSD(), *parts)
	if err != nil || splitTot == nil || splitTot.Amount.Int64() != -100000 {
		t.Fatalf("SplitQ(4096) total: %v err=%v", splitTot, err)
	}
}

func TestBoundaryChecks(t *testing.T) {
	u, err := lc.Usd(big.NewInt(100))
	if err != nil {
		t.Fatalf("Usd: %v", err)
	}
	if _, err := lc.SplitQ(u, big.NewInt(-1)); err == nil {
		t.Fatal("expected error for negative Nat divisor in SplitQ")
	}
	if _, err := lc.AllocateQ(u, []*big.Int{big.NewInt(-1), big.NewInt(2)}); err == nil {
		t.Fatal("expected error for negative Nat weight in AllocateQ")
	}
	if _, err := lc.MkRate(big.NewInt(-1), big.NewInt(2)); err == nil {
		t.Fatal("expected error for negative Nat mantissa in MkRate")
	}
	j, err := lc.Jpy(big.NewInt(100))
	if err != nil {
		t.Fatalf("Jpy: %v", err)
	}
	sum, err := lc.AddQ(u, j)
	if err != nil {
		t.Fatalf("AddQ: %v", err)
	}
	if sum != nil {
		t.Fatalf("expected nil for USD+JPY, got %+v", *sum)
	}
	if _, err := lc.MulDivQ(u, big.NewInt(-1), big.NewInt(31), lc.LeanCentsRoundingModeHalfEven()); err == nil {
		t.Fatal("expected error for negative Nat numerator in MulDivQ")
	}
	if _, err := lc.MulDivQ(u, big.NewInt(17), big.NewInt(-1), lc.LeanCentsRoundingModeHalfEven()); err == nil {
		t.Fatal("expected error for negative Nat denominator in MulDivQ")
	}
}

func TestProrationDiffersFromDailyRounding(t *testing.T) {
	m, err := lc.Usd(big.NewInt(10000))
	if err != nil {
		t.Fatalf("Usd: %v", err)
	}
	prorated, err := lc.MulDivQ(m, big.NewInt(17), big.NewInt(31), lc.LeanCentsRoundingModeHalfEven())
	if err != nil || prorated == nil {
		t.Fatalf("MulDivQ: res=%v err=%v", prorated, err)
	}
	daily, err := lc.DivQ(m, big.NewInt(31), lc.LeanCentsRoundingModeHalfEven())
	if err != nil || daily == nil {
		t.Fatalf("DivQ: res=%v err=%v", daily, err)
	}
	if prorated.Currency != lc.LeanCentsCurrencyUSD() || prorated.Amount.String() != "5484" {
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
