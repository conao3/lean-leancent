import json
import unittest
from pathlib import Path

from pydantic import ValidationError

import leancent as lc

FIXTURES = json.loads(
    (Path(__file__).resolve().parents[2] / "parity-cases.json").read_text(encoding="utf-8")
)

CURRENCIES = {
    "USD": lc.Currency.USD,
    "JPY": lc.Currency.JPY,
}

MODES = {
    "halfEven": lc.RoundingMode.halfEven,
    "halfUp": lc.RoundingMode.halfUp,
}

EXPECTED_CATEGORIES = [
    "allocate",
    "arithmetic",
    "div",
    "format",
    "mulDiv",
    "percent",
    "split",
    "total",
]

EXPECTED_COUNTS = {
    "allocate": 14,
    "arithmetic": 6,
    "div": 12,
    "format": 12,
    "mulDiv": 14,
    "percent": 13,
    "split": 5,
    "total": 5,
}


class ParityTest(unittest.TestCase):
    def test_fixture_categories(self) -> None:
        self.assertEqual(sorted(FIXTURES.keys()), EXPECTED_CATEGORIES)
        total_count = 0
        for cat in EXPECTED_CATEGORIES:
            cases = FIXTURES[cat]
            self.assertEqual(len(cases), EXPECTED_COUNTS[cat], msg=f"count mismatch for {cat}")
            total_count += len(cases)
            keys = [
                tc["name"] if "name" in tc else json.dumps(tc, sort_keys=True)
                for tc in cases
            ]
            self.assertEqual(len(set(keys)), len(keys), msg=f"duplicate case in {cat}")
        self.assertEqual(total_count, 81)

    def test_constructors_and_currency_queries(self) -> None:
        self.assertEqual(lc.currency_code(lc.Currency.USD), "USD")
        self.assertEqual(lc.currency_code(lc.Currency.JPY), "JPY")
        self.assertEqual(lc.currency_decimals(lc.Currency.USD), 2)
        self.assertEqual(lc.currency_decimals(lc.Currency.JPY), 0)
        self.assertEqual(lc.zero(lc.Currency.USD), lc.usd(0))
        self.assertEqual(lc.zero(lc.Currency.JPY), lc.jpy(0))
        self.assertEqual(lc.mk_money(lc.Currency.USD, 1234), lc.usd(1234))
        self.assertEqual(lc.mk_money(lc.Currency.JPY, -500), lc.jpy(-500))
        self.assertEqual(lc.neg(lc.usd(1234)), lc.usd(-1234))
        self.assertEqual(lc.neg(lc.jpy(-500)), lc.jpy(500))
        self.assertEqual(lc.neg(lc.zero(lc.Currency.USD)), lc.zero(lc.Currency.USD))

    def test_allocate(self) -> None:
        for tc in FIXTURES["allocate"]:
            with self.subTest(tc["name"]):
                m = lc.mk_money(CURRENCIES[tc["currency"]], int(tc["amount"]))
                res = lc.allocate(m, [int(w) for w in tc["weights"]])
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    assert res is not None
                    self.assertEqual([str(p.amount) for p in res], tc["expected"])
                    self.assertTrue(all(p.currency == CURRENCIES[tc["currency"]] for p in res))

    def test_split(self) -> None:
        for tc in FIXTURES["split"]:
            with self.subTest(tc["name"]):
                m = lc.mk_money(CURRENCIES[tc["currency"]], int(tc["amount"]))
                res = lc.split(m, int(tc["k"]))
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    assert res is not None
                    self.assertEqual([str(p.amount) for p in res], tc["expected"])
                    self.assertTrue(all(p.currency == CURRENCIES[tc["currency"]] for p in res))

    def test_div(self) -> None:
        for tc in FIXTURES["div"]:
            with self.subTest(tc["name"]):
                m = lc.mk_money(CURRENCIES[tc["currency"]], int(tc["amount"]))
                res = lc.div(m, int(tc["d"]), MODES[tc["mode"]])
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    assert res is not None
                    self.assertEqual(res.currency, CURRENCIES[tc["currency"]])
                    self.assertEqual(str(res.amount), tc["expected"])

    def test_mul_div(self) -> None:
        for tc in FIXTURES["mulDiv"]:
            with self.subTest(tc["name"]):
                m = lc.mk_money(CURRENCIES[tc["currency"]], int(tc["amount"]))
                res = lc.mul_div(m, int(tc["num"]), int(tc["den"]), MODES[tc["mode"]])
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    assert res is not None
                    self.assertEqual(res.currency, CURRENCIES[tc["currency"]])
                    self.assertEqual(str(res.amount), tc["expected"])

    def test_percent(self) -> None:
        for tc in FIXTURES["percent"]:
            with self.subTest(tc["name"]):
                m = lc.mk_money(CURRENCIES[tc["currency"]], int(tc["amount"]))
                r = lc.mk_rate(int(tc["mantissa"]), int(tc["exponent"]))
                res = lc.percent(m, r, MODES[tc["mode"]])
                self.assertEqual(res.currency, CURRENCIES[tc["currency"]])
                self.assertEqual(str(res.amount), tc["expected"])

    def test_arithmetic(self) -> None:
        for tc in FIXTURES["arithmetic"]:
            with self.subTest(f"{tc['op']} {tc['a']} {tc['b']}"):
                a = lc.mk_money(CURRENCIES[tc["a"][0]], int(tc["a"][1]))
                b = lc.mk_money(CURRENCIES[tc["b"][0]], int(tc["b"][1]))
                res = lc.add(a, b) if tc["op"] == "add" else lc.sub(a, b)
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    assert res is not None
                    self.assertEqual(res.currency, CURRENCIES[tc["expected"][0]])
                    self.assertEqual(str(res.amount), tc["expected"][1])

    def test_total(self) -> None:
        for tc in FIXTURES["total"]:
            with self.subTest(tc["currency"]):
                items = [lc.mk_money(CURRENCIES[c], int(amt)) for c, amt in tc["items"]]
                res = lc.total(CURRENCIES[tc["currency"]], items)
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    assert res is not None
                    self.assertEqual(res.currency, CURRENCIES[tc["currency"]])
                    self.assertEqual(str(res.amount), tc["expected"])

    def test_format(self) -> None:
        for tc in FIXTURES["format"]:
            with self.subTest(f"{tc['currency']} {tc['amount']}"):
                m = lc.mk_money(CURRENCIES[tc["currency"]], int(tc["amount"]))
                self.assertEqual(lc.format_money(m), tc["expected"])

    def test_boundary_checks(self) -> None:
        with self.assertRaises(ValidationError):
            lc.TaggedMoney(currency="EUR", amount=100)  # type: ignore[arg-type]
        with self.assertRaises(ValidationError):
            lc.Rate(mantissa=-1, exponent=2)
        for bad_bool in (True, False):
            with self.assertRaises((ValidationError, TypeError)):
                lc.usd(bad_bool)
            with self.assertRaises((ValidationError, TypeError)):
                lc.jpy(bad_bool)
            with self.assertRaises((ValidationError, TypeError)):
                lc.mk_money(lc.Currency.USD, bad_bool)
            with self.assertRaises((ValidationError, TypeError)):
                lc.split(lc.usd(100), bad_bool)
            with self.assertRaises((ValidationError, TypeError)):
                lc.div(lc.usd(100), bad_bool, lc.RoundingMode.halfEven)
            with self.assertRaises((ValidationError, TypeError)):
                lc.mk_rate(bad_bool, 2)
            with self.assertRaises((ValidationError, TypeError)):
                lc.TaggedMoney(currency=lc.Currency.USD, amount=bad_bool)
            with self.assertRaises((ValidationError, TypeError)):
                lc.Rate(mantissa=bad_bool, exponent=0)
        with self.assertRaises((ValidationError, ValueError, TypeError)):
            lc.split(lc.usd(100), -1)
        with self.assertRaises((ValidationError, ValueError, TypeError)):
            lc.div(lc.usd(100), -1, lc.RoundingMode.halfEven)
        with self.assertRaises((ValidationError, ValueError, TypeError)):
            lc.allocate(lc.usd(100), [-1, 2])
        with self.assertRaises((ValidationError, ValueError, TypeError)):
            lc.mk_rate(825, -1)

    def test_compositional_invariants(self) -> None:
        samples = [
            lc.usd(0),
            lc.usd(10000),
            lc.usd(-99999),
            lc.jpy(1234567),
            lc.jpy(-(10**23) - 7),
        ]
        for m in samples:
            c = m.currency
            self.assertEqual(lc.add(m, lc.neg(m)), lc.zero(c))
            self.assertEqual(lc.sub(m, m), lc.zero(c))
            self.assertEqual(lc.neg(lc.neg(m)), m)

            parts = lc.split(m, 7)
            self.assertIsNotNone(parts)
            assert parts is not None
            self.assertEqual(lc.total(c, parts), m)

            shares = lc.allocate(m, [3, 0, 5, 2])
            self.assertIsNotNone(shares)
            assert shares is not None
            self.assertEqual(lc.total(c, shares), m)

            for mode in (lc.RoundingMode.halfEven, lc.RoundingMode.halfUp):
                p1 = lc.percent(m, lc.mk_rate(85, 1), mode)
                p2 = lc.percent(m, lc.mk_rate(850, 2), mode)
                md = lc.mul_div(m, 85, 1000, mode)
                self.assertEqual(p1, p2)
                self.assertEqual(p1, md)

    def test_recursion_limit_preserved_on_import(self) -> None:
        import os
        import subprocess
        import sys

        env = os.environ.copy()
        code = (
            "import sys; "
            "sys.setrecursionlimit(800); "
            "import leancent; "
            "assert sys.getrecursionlimit() == 800, sys.getrecursionlimit(); "
            "assert leancent.total(leancent.Currency.USD, [leancent.usd(1)] * 4096).amount == 4096"
        )
        proc = subprocess.run(
            [sys.executable, "-c", code],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, msg=f"stderr={proc.stderr}")

    def test_large_4096_stack_safe(self) -> None:
        n = 4096
        items = [lc.usd((-1 if i % 3 == 0 else 1) * (i + 1)) for i in range(n)]
        expected_sum = sum((-1 if i % 3 == 0 else 1) * (i + 1) for i in range(n))
        res = lc.total(lc.Currency.USD, items)
        self.assertIsNotNone(res)
        assert res is not None
        self.assertEqual(res.currency, lc.Currency.USD)
        self.assertEqual(res.amount, expected_sum)

        late_mismatch = items[:-1] + [lc.jpy(1)]
        self.assertIsNone(lc.total(lc.Currency.USD, late_mismatch))

        ws = [0 if i % 7 == 0 else (i % 5) + 1 for i in range(n)]
        total_w = sum(ws)
        shares = lc.allocate(lc.usd(-100000), ws)
        self.assertIsNotNone(shares)
        assert shares is not None
        self.assertEqual(len(shares), n)
        rem = total_w
        for w, s in zip(ws, shares):
            rem_next = rem - w
            expected = -((100000 * rem) // total_w - (100000 * rem_next) // total_w)
            self.assertEqual(s.currency, lc.Currency.USD)
            self.assertEqual(s.amount, expected)
            if w == 0:
                self.assertEqual(s.amount, 0)
            rem = rem_next
        tot = lc.total(lc.Currency.USD, shares)
        self.assertIsNotNone(tot)
        assert tot is not None
        self.assertEqual(tot.currency, lc.Currency.USD)
        self.assertEqual(tot.amount, -100000)

        parts = lc.split(lc.usd(-100000), n)
        self.assertIsNotNone(parts)
        assert parts is not None
        self.assertEqual(len(parts), n)
        q, r = -(100000 // n), 100000 % n
        for i, p in enumerate(parts):
            self.assertEqual(p.currency, lc.Currency.USD)
            self.assertEqual(p.amount, q - 1 if i < r else q)
        split_tot = lc.total(lc.Currency.USD, parts)
        self.assertIsNotNone(split_tot)
        assert split_tot is not None
        self.assertEqual(split_tot.amount, -100000)

    def test_proration_differs_from_daily_rounding(self) -> None:
        prorated = lc.mul_div(lc.usd(10000), 17, 31, lc.RoundingMode.halfEven)
        daily = lc.div(lc.usd(10000), 31, lc.RoundingMode.halfEven)
        self.assertIsNotNone(prorated)
        self.assertIsNotNone(daily)
        assert prorated is not None and daily is not None
        self.assertEqual(prorated.currency, lc.Currency.USD)
        self.assertEqual(prorated.amount, 5484)
        self.assertEqual(daily.amount * 17, 5491)
        self.assertNotEqual(prorated.amount, daily.amount * 17)
        with self.assertRaises((ValidationError, ValueError, TypeError)):
            lc.mul_div(lc.usd(10000), -1, 31, lc.RoundingMode.halfEven)
        with self.assertRaises((ValidationError, ValueError, TypeError)):
            lc.mul_div(lc.usd(10000), 17, -1, lc.RoundingMode.halfEven)


if __name__ == "__main__":
    unittest.main()
