from leancents.generated import leancents as lc

shares = lc.allocate_q(lc.usd(10), [1, 1, 1, 1, 1, 1, 1, 1, 1, 91])
assert shares is not None
print("allocate $0.10 by [1..1, 91]:", [lc.format(s) for s in shares])

rate = lc.mkRate(825, 2)
tax_even = lc.percent(lc.usd(200), rate, lc.LeanCents_RoundingMode.halfEven)
tax_up = lc.percent(lc.usd(200), rate, lc.LeanCents_RoundingMode.halfUp)
print("8.25% of $2.00:", {"halfEven": lc.format(tax_even), "halfUp": lc.format(tax_up)})
