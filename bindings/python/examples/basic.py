import leancents

ten_cents = leancents.usd(10)
weights = [1, 1, 1, 1, 1, 1, 1, 1, 1, 91]
shares = leancents.allocate(ten_cents, weights)
assert shares is not None
print("allocate $0.10 by [1..1, 91]:", [leancents.format_money(p) for p in shares])

two_dollars = leancents.usd(200)
tax_rate = leancents.mk_rate(825, 2)
tax_even = leancents.percent(two_dollars, tax_rate, leancents.RoundingMode.halfEven)
tax_up = leancents.percent(two_dollars, tax_rate, leancents.RoundingMode.halfUp)
print(
    "8.25% of $2.00:",
    {
        "halfEven": leancents.format_money(tax_even),
        "halfUp": leancents.format_money(tax_up),
    },
)
