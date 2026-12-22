"""Random differential runner: `python tests/diff_runner.py CASES.json` (see `make test-diff`)."""

import json
import sys

import leancent as lc

OPS = [
    "add",
    "allocate",
    "currencyCode",
    "currencyDecimals",
    "div",
    "format",
    "mulDiv",
    "neg",
    "percent",
    "split",
    "sub",
    "total",
    "zero",
]
CURRENCIES = {"USD": lc.Currency.USD, "JPY": lc.Currency.JPY}
CODES = {v: k for k, v in CURRENCIES.items()}
MODES = {"halfUp": lc.RoundingMode.halfUp, "halfEven": lc.RoundingMode.halfEven}


def fail(msg: str) -> None:
    print(f"Python differential: {msg}", file=sys.stderr)
    sys.exit(1)


def money(pair):
    return lc.mk_money(CURRENCIES[pair[0]], int(pair[1]))


def show(m):
    return [CODES[m.currency], str(m.amount)]


def show_opt(m):
    return None if m is None else show(m)


def show_list(ms):
    return None if ms is None else [show(m) for m in ms]


def run(tc):
    op = tc["op"]
    if op == "add":
        return show_opt(lc.add(money(tc["a"]), money(tc["b"])))
    if op == "sub":
        return show_opt(lc.sub(money(tc["a"]), money(tc["b"])))
    if op == "allocate":
        return show_list(lc.allocate(money(tc["money"]), [int(w) for w in tc["weights"]]))
    if op == "split":
        return show_list(lc.split(money(tc["money"]), int(tc["k"])))
    if op == "div":
        return show_opt(lc.div(money(tc["money"]), int(tc["d"]), MODES[tc["mode"]]))
    if op == "mulDiv":
        return show_opt(
            lc.mul_div(money(tc["money"]), int(tc["num"]), int(tc["den"]), MODES[tc["mode"]])
        )
    if op == "percent":
        rate = lc.mk_rate(int(tc["mantissa"]), int(tc["exponent"]))
        return show(lc.percent(money(tc["money"]), rate, MODES[tc["mode"]]))
    if op == "total":
        return show_opt(lc.total(CURRENCIES[tc["currency"]], [money(p) for p in tc["items"]]))
    if op == "format":
        return lc.format_money(money(tc["money"]))
    if op == "neg":
        return show(lc.neg(money(tc["money"])))
    if op == "zero":
        return show(lc.zero(CURRENCIES[tc["currency"]]))
    if op == "currencyCode":
        return lc.currency_code(CURRENCIES[tc["currency"]])
    if op == "currencyDecimals":
        return str(lc.currency_decimals(CURRENCIES[tc["currency"]]))
    fail(f"unknown operation {op}")


def main() -> None:
    if len(sys.argv) != 2:
        print("usage: python tests/diff_runner.py CASES.json", file=sys.stderr)
        sys.exit(2)
    with open(sys.argv[1], encoding="utf-8") as f:
        doc = json.load(f)
    cases = doc["cases"]
    per_op = doc["perOp"]
    if sorted(doc["counts"]) != OPS:
        fail(f"unexpected operations {sorted(doc['counts'])}")
    seen = dict.fromkeys(OPS, 0)
    for tc in cases:
        if tc["op"] not in seen:
            fail(f"unknown operation {tc['op']}")
        seen[tc["op"]] += 1
    for op in OPS:
        if doc["counts"][op] != per_op or seen[op] != per_op:
            fail(f"count mismatch for {op}: declared {doc['counts'][op]}, found {seen[op]}")
    if not cases or len(cases) != len(OPS) * per_op:
        fail(f"case count {len(cases)} does not match {len(OPS)} x {per_op}")
    mismatches = 0
    for i, tc in enumerate(cases):
        got = run(tc)
        if got != tc["expected"]:
            mismatches += 1
            if mismatches <= 10:
                print(
                    f"case {i} ({tc['op']}): expected {json.dumps(tc['expected'])}, "
                    f"got {json.dumps(got)}",
                    file=sys.stderr,
                )
    if mismatches:
        fail(f"{mismatches}/{len(cases)} cases differ from Lean")
    print(
        f"Python: {len(cases)}/{len(cases)} differential cases match Lean "
        f"(seed {doc['seed']}, {len(OPS)} operations x {per_op})"
    )


if __name__ == "__main__":
    main()
