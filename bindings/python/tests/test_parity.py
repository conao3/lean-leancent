import json
import unittest
from pathlib import Path

from pydantic import ValidationError

from leancents.generated import leancents as lc

FIXTURES = json.loads(
    (Path(__file__).resolve().parents[2] / "parity-cases.json").read_text(encoding="utf-8")
)

CURRENCIES = {
    "USD": lc.LeanCents_Currency.USD,
    "JPY": lc.LeanCents_Currency.JPY,
}

MODES = {
    "halfEven": lc.LeanCents_RoundingMode.halfEven,
    "halfUp": lc.LeanCents_RoundingMode.halfUp,
}


EXPECTED_CATEGORIES = [
    "allocate",
    "arithmetic",
    "div",
    "format",
    "percent",
    "split",
    "total",
]


class ParityTest(unittest.TestCase):
    def test_fixture_categories(self) -> None:
        self.assertEqual(sorted(FIXTURES.keys()), EXPECTED_CATEGORIES)

    def test_allocate(self) -> None:
        for tc in FIXTURES["allocate"]:
            with self.subTest(tc["name"]):
                m = lc.mkMoney(CURRENCIES[tc["currency"]], int(tc["amount"]))
                res = lc.allocate_q(m, [int(w) for w in tc["weights"]])
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    self.assertEqual([str(p.amount) for p in res], tc["expected"])
                    self.assertTrue(all(p.currency == CURRENCIES[tc["currency"]] for p in res))

    def test_split(self) -> None:
        for tc in FIXTURES["split"]:
            with self.subTest(tc["name"]):
                m = lc.mkMoney(CURRENCIES[tc["currency"]], int(tc["amount"]))
                res = lc.split_q(m, int(tc["k"]))
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    self.assertEqual([str(p.amount) for p in res], tc["expected"])

    def test_div(self) -> None:
        for tc in FIXTURES["div"]:
            with self.subTest(tc["name"]):
                m = lc.mkMoney(CURRENCIES[tc["currency"]], int(tc["amount"]))
                res = lc.div_q(m, int(tc["d"]), MODES[tc["mode"]])
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    self.assertEqual(str(res.amount), tc["expected"])

    def test_percent(self) -> None:
        for tc in FIXTURES["percent"]:
            with self.subTest(tc["name"]):
                m = lc.mkMoney(CURRENCIES[tc["currency"]], int(tc["amount"]))
                r = lc.mkRate(int(tc["mantissa"]), int(tc["exponent"]))
                res = lc.percent(m, r, MODES[tc["mode"]])
                self.assertEqual(str(res.amount), tc["expected"])

    def test_arithmetic(self) -> None:
        for tc in FIXTURES["arithmetic"]:
            with self.subTest(f"{tc['op']} {tc['a']} {tc['b']}"):
                a = lc.mkMoney(CURRENCIES[tc["a"][0]], int(tc["a"][1]))
                b = lc.mkMoney(CURRENCIES[tc["b"][0]], int(tc["b"][1]))
                res = lc.add_q(a, b) if tc["op"] == "add" else lc.sub_q(a, b)
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    self.assertEqual(res.currency, CURRENCIES[tc["expected"][0]])
                    self.assertEqual(str(res.amount), tc["expected"][1])

    def test_total(self) -> None:
        for tc in FIXTURES["total"]:
            with self.subTest(tc["currency"]):
                items = [lc.mkMoney(CURRENCIES[c], int(amt)) for c, amt in tc["items"]]
                res = lc.total_q(CURRENCIES[tc["currency"]], items)
                if tc["expected"] is None:
                    self.assertIsNone(res)
                else:
                    self.assertIsNotNone(res)
                    self.assertEqual(str(res.amount), tc["expected"])

    def test_format(self) -> None:
        for tc in FIXTURES["format"]:
            with self.subTest(f"{tc['currency']} {tc['amount']}"):
                m = lc.mkMoney(CURRENCIES[tc["currency"]], int(tc["amount"]))
                self.assertEqual(lc.format(m), tc["expected"])

    def test_boundary_checks(self) -> None:
        with self.assertRaises(ValidationError):
            lc.LeanCents_TaggedMoney(currency="EUR", amount=100)  # type: ignore[arg-type]
        with self.assertRaises(ValidationError):
            lc.LeanCents_Rate(mantissa=-1, exponent=2)
        with self.assertRaises((ValueError, TypeError)):
            lc.split_q(lc.usd(100), -1)
        with self.assertRaises((ValueError, TypeError)):
            lc.allocate_q(lc.usd(100), [-1, 2])

    def test_recursion_limit_preserved_on_import(self) -> None:
        import os
        import subprocess
        import sys

        env = os.environ.copy()
        code = (
            "import sys; "
            "sys.setrecursionlimit(800); "
            "import leancents; "
            "assert sys.getrecursionlimit() == 800, sys.getrecursionlimit(); "
            "assert leancents.total(leancents.Currency.USD, [leancents.usd(1)] * 4096).amount == 4096"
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
        import leancents as pub

        n = 4096
        items = [pub.usd((-1 if i % 3 == 0 else 1) * (i + 1)) for i in range(n)]
        expected_sum = sum((-1 if i % 3 == 0 else 1) * (i + 1) for i in range(n))
        res = pub.total(pub.Currency.USD, items)
        self.assertIsNotNone(res)
        assert res is not None
        self.assertEqual(res.currency, pub.Currency.USD)
        self.assertEqual(res.amount, expected_sum)

        late_mismatch = items[:-1] + [pub.jpy(1)]
        self.assertIsNone(pub.total(pub.Currency.USD, late_mismatch))

        ws = [0 if i % 7 == 0 else (i % 5) + 1 for i in range(n)]
        total_w = sum(ws)
        shares = pub.allocate(pub.usd(-100000), ws)
        self.assertIsNotNone(shares)
        assert shares is not None
        self.assertEqual(len(shares), n)
        rem = total_w
        for w, s in zip(ws, shares):
            rem_next = rem - w
            expected = -((100000 * rem) // total_w - (100000 * rem_next) // total_w)
            self.assertEqual(s.currency, pub.Currency.USD)
            self.assertEqual(s.amount, expected)
            if w == 0:
                self.assertEqual(s.amount, 0)
            rem = rem_next
        tot = pub.total(pub.Currency.USD, shares)
        self.assertIsNotNone(tot)
        assert tot is not None
        self.assertEqual(tot.currency, pub.Currency.USD)
        self.assertEqual(tot.amount, -100000)

        parts = pub.split(pub.usd(-100000), n)
        self.assertIsNotNone(parts)
        assert parts is not None
        self.assertEqual(len(parts), n)
        q, r = -(100000 // n), 100000 % n
        for i, p in enumerate(parts):
            self.assertEqual(p.currency, pub.Currency.USD)
            self.assertEqual(p.amount, q - 1 if i < r else q)
        split_tot = pub.total(pub.Currency.USD, parts)
        self.assertIsNotNone(split_tot)
        assert split_tot is not None
        self.assertEqual(split_tot.amount, -100000)


if __name__ == "__main__":
    unittest.main()
