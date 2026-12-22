import leancent

parts = leancent.split(leancent.usd(10000), 3)
assert parts is not None
print("split $100.00 three ways:", [leancent.format_money(p) for p in parts])

ten_cents = leancent.usd(10)
weights = [1, 1, 1, 1, 1, 1, 1, 1, 1, 91]
shares = leancent.allocate(ten_cents, weights)
assert shares is not None
print("allocate $0.10 by [1..1, 91]:", [leancent.format_money(p) for p in shares])

two_dollars = leancent.usd(200)
tax_rate = leancent.mk_rate(825, 2)
tax_even = leancent.percent(two_dollars, tax_rate, leancent.RoundingMode.halfEven)
tax_up = leancent.percent(two_dollars, tax_rate, leancent.RoundingMode.halfUp)
print(
    "8.25% of $2.00:",
    {
        "halfEven": leancent.format_money(tax_even),
        "halfUp": leancent.format_money(tax_up),
    },
)
