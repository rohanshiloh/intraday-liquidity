# Intraday Liquidity

**[Running Balances and the Low Point of the Day, in q/KDB+](https://rohanshiloh.github.io/intraday-liquidity/)**

Part V of **Day, Life, Order, Path & Cash in q/KDB+**: I. Day, [*Market Risk VaR*](https://rohanshiloh.github.io/var-agg/) · II. Life, [*Counterparty Risk and xVA*](https://rohanshiloh.github.io/xva-ccr/xVA.html) · III. Order, [*Pre-Trade Risk*](https://rohanshiloh.github.io/Pre-Trade-Risk/) · IV. Path, in preparation · V. Cash, this paper.

rohanshiloh@outlook.com

A bank can end the day square and still have run out of money at noon. Intraday liquidity is how far each account falls below zero before its receipts catch up with its payments: `neg 0&min sums amt`. This repo builds it in pure q, on a synthetic year of 205,500 payments across four accounts:

- the running balance and its low point, in batch and live, with late messages
- the BCBS 248 monitoring tools, as used in OSFI's LAR chapter 7
- forecast against actual, split exactly into timing, amount, missing and unexpected; what is still unsettled or overdue
- early-warning bands by time of day, and how often they really fire
- a payment queue that trades delay against peak usage, a gridlock routine, and the game that makes every bank wait
- four stress scenarios, and a buffer sized by the VaR paper's own quantile
- how much cash each account should hold, given what cash and credit lines cost
- the crash of Parts I to III, arriving as a margin call; a contingency plan timed against it
- Part IV's question: how much of the peak is the order of payments
- the second line: an out-of-sample test of the buffer, and who funds us

All flows, balances, prices and limits are synthetic.

## Files

| File | What it is |
|---|---|
| `index.html` | The paper |
| `liq.q` | The engine |
| `dump.q` | 67 tests, PASS or FAIL |
| `mirror.py` | `liq.q` in NumPy, step for step: every number in the paper. Writes `res.json` |

## Run

`liq.q` loads `var.q` from the VaR paper. Copy it in; `.gitignore` keeps it out of commits.

```
cd ~/Code/intraday-liquidity && cp ../var-agg/var.q .
cd ~/Code/intraday-liquidity && q dump.q
cd ~/Code/intraday-liquidity && python3 mirror.py
```

- `q dump.q` needs kdb+ 4.0 or later, or KDB-X.
- `mirror.py` needs only NumPy.

## Status

`mirror.py` runs, and every number in the paper comes from it. `q dump.q` passes all 67 tests on KDB-X 5.0, so q agrees with the mirror.
