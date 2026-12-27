# leancent Usage, Allocation, Ledger & Rounding Reference

## Lean API Examples

```lean
import Leancent
open Leancent

#eval toString (usd 150 + usd 250)                         -- "USD 4.00"
#eval toString (jpy 500 - jpy 800)                         -- "JPY -300"
-- usd 1 + jpy 1                                           -- compile-time type error

#eval ((usd 10000).split 3).map (fun m => m.amount)                 -- [3334, 3333, 3333]
#eval ((usd (-10000)).split? 3).map (fun xs => xs.map (fun m => m.amount))     -- some [-3334, -3333, -3333]
#eval ((usd 10000).allocate [50, 30, 20]).map (fun m => m.amount)   -- [5000, 3000, 2000]
#eval ((usd 2).allocate [1, 1, 1, 1]).map (fun m => m.amount)       -- [1, 0, 1, 0] (cumulative thresholds)
#eval ((usd 2).split 4).map (fun m => m.amount)                     -- [1, 1, 0, 0] (front-loaded remainder)

#eval ((usd 10000).mulDiv 17 31 .halfEven).amount          -- 5484 ($100 * 17/31 rounded once)
#eval ((usd 10000).percent 8.25 .halfEven).amount          -- 825  (decimal literal without Float)
#eval ((usd 5).divRound 2 .halfUp).amount                  -- 3
#eval ((usd 5).divRound 2 .halfEven).amount                -- 2
```

`split m k h`, `allocate m ws h`, `divRound m d mode h`, and `mulDiv m num den mode h` require a proof `h` that the divisor, denominator, or weight sum is positive. Literal arguments discharge `h` automatically; runtime inputs use `split?`, `allocate?`, `div?`, and `mulDiv?`, which return `none` on zero or empty divisors.

Before passing untrusted input, cap the part count of `split` (output list length) and the exponent of `Rate` (`percent` computes `10 ^ exponent`).

## Largest Remainders & Double-Entry Ledger

- **Hamilton allocation (`Money.allocateLargest`)**: Rounds each proportional share of magnitude down, assigns one unit to each of the largest remaining fractions in descending order (ties broken by input order), and restores sign. Zero weights receive zero. `allocateLargest?` returns `none` on empty or all-zero weights. Proved by `Money.total_allocateLargest` (conservation) and `Money.allocateLargest_quota` (`|share * sumWeights - amount * weight| < sumWeights`). Cap weight count on untrusted inputs (matching remainders can be quadratic).
- **Double-entry ledger (`Ledger c`)**: Holds single-currency transactions of `Posting c` account/amount pairs. `Transaction.check?` accepts batches summing to zero; `.transfer` subtracts from source and adds to destination. `Ledger.net_zero` and `Ledger.net_post` prove conservation after combining repeated accounts.

```lean
import Leancent
open Leancent

#eval ((usd 1).allocateLargest [1, 5, 2]).map (fun m => m.amount)  -- [0, 1, 0]
def book := ({} : Ledger .USD).post (.transfer "cash" "rent" (usd 250))
#eval (book.balance "cash").amount                         -- -250
#eval book.net.amount                                      -- 0
```

### CLI

```sh
lake exe leancent split USD 2 3                       # 1 1 0
lake exe leancent allocate JPY -1 1 5 2               # 0 -1 0
lake exe leancent ledger USD bank -10 fee 4 fee 6
# bank USD -0.10
# fee USD 0.10
```

Accepts `USD` or `JPY` and signed integer minor units; invalid input exits with status `1`.

## Rounding Modes

Rounding operates on magnitude and reapplies the sign, making every mode symmetric around zero:

| Mode | Non-tie | Tie (exact `.5`) | Examples |
| --- | --- | --- | --- |
| `halfUp` | nearest | away from zero | `5/2 = 3`, `-5/2 = -3` |
| `halfEven` | nearest | to the even neighbor | `5/2 = 2`, `7/2 = 4`, `-5/2 = -2` |
