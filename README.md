# Intraday Liquidity on a Live Tickerplant

**[Running Balances and the Low Point of the Day, in q/KDB+](https://rohanshiloh.github.io/intraday-liquidity/)**

Part V of **Day, Life, Order, Path & Cash in q/KDB+**: I. Day, [*Market Risk VaR*](https://rohanshiloh.github.io/var-agg/) · II. Life, [*Counterparty Risk and xVA*](https://rohanshiloh.github.io/xva-ccr/xVA.html) · III. Order, [*Pre-Trade Risk*](https://rohanshiloh.github.io/Pre-Trade-Risk/) · IV. Path, [*Path Risk*](https://rohanshiloh.github.io/path-sequence-risk/) · V. Cash, this paper.

rohanshiloh@outlook.com

A bank can end the day square and still have run out of money at noon. Intraday liquidity is how far each account falls below zero before its receipts catch up with its payments: `neg 0&min sums amt`. This repo builds it in pure q, on a synthetic year of 205,500 payments across four accounts:

- the running balance and its low point, in batch and live, with late messages
- the BCBS 248 monitoring tools, as used in OSFI's LAR chapter 7
- who causes the peak: a split by business that adds up exactly
- matching payments when references break
- a new client's effect on every buffer, and the cap that makes it acceptable
- which assumption moves the buffer most
- forecast against actual, split exactly into timing, amount, missing and unexpected; what is still unsettled or overdue
- early-warning bands by time of day, and how often they really fire
- a payment queue that trades delay against peak usage, a gridlock routine, and the game that makes every bank wait
- four stress scenarios, one at a time and in pairs, and a buffer sized by the VaR paper's own quantile
- how much cash each account should hold, given what cash and credit lines cost
- the crash of Parts I to III, arriving as a margin call; a contingency plan timed against it
- Part IV's question: how much of the peak is the order of payments
- how sure the buffer is: a range from 1,000 resampled years
- which limit was in force at a breach, as the log stood then and as it reads now
- the second line: an out-of-sample test of the buffer, and who funds us

All flows, balances, prices and limits are synthetic.

## Files

| File | What it is |
|---|---|
| `index.html` | The paper |
| `liq.q` | The engine |
| `desk.q` | What the desk is told: usage, bands, alerts, recovery. Run by the live engine and by the tests |
| `dump.q` | 100 tests, PASS or FAIL |
| `dashboard.jpg` | The crash day on Grafana |
| `mirror.py` | `liq.q` in NumPy, step for step: every number in the paper. Writes `res.json` |
| `limits.q` | Which limit was in force: a log of changes with two times. Shared with Pre-Trade Risk |
| `sym.q` | The tickerplant's schema: `pay`, `liq`, `alert` |
| `feed.q` | Plays the quiet day or the crash day into the tickerplant, late messages included |
| `rte.q` | The engine, live: balances, low points and alerts; replays the log on restart |
| `met.q` | The engine's `/metrics` page, in Prometheus text format |
| `mon.q` | The desk's console: room, alerts, what is overdue, what-if caps and plans, live = batch |
| `lat.q` | Time per payment; writes `lat.json`, which the paper reads |
| `setup.sh`, `warp.yaml` | Fetch the KX tickerplant; start the stack, one process per tab |

## Run

`liq.q` loads `var.q` from the VaR paper. Copy it in; `.gitignore` keeps it out of commits.

```
cd ~/Code/intraday-liquidity && cp ../var-agg/var.q .
cd ~/Code/intraday-liquidity && q dump.q
cd ~/Code/intraday-liquidity && python3 mirror.py
```

- `q dump.q` needs kdb+ 4.0 or later, or KDB-X.
- `mirror.py` needs only NumPy.

## Live

`setup.sh` fetches KX's `tick.q`, `u.q` and `r.q` (not redistributed here) and links `sym.q` as the schema. One process per tab, in this order, or `warp.yaml`:

```
cd ~/Code/intraday-liquidity && ./setup.sh
cd ~/Code/intraday-liquidity && q tick.q sym ./log -p 5060
cd ~/Code/intraday-liquidity && q tick/r.q :5060 -p 5061
cd ~/Code/intraday-liquidity && q rte.q :5060 -p 5062
cd ~/Code/intraday-liquidity && q mon.q
cd ~/Code/intraday-liquidity && q feed.q :5060 -day crash -speed 600
```

In `mon.q`: `room[]`, `alerts[]`, `due[]`, ``cap[`LYNX;4e7]``, ``plan[`FEDW;.7]``, `pays 10`, and `same[]`, which checks the live session against the same day run offline. Stop `rte.q` mid-day and start it again: it replays the log and carries on.

### On a dashboard

[tick-watch](https://github.com/rohanshiloh/tick-watch) scrapes the engine's `/metrics` every second and has a Grafana dashboard and three alerts for it. A slower day is easier to watch:

```
cd ~/Code/tick-watch && ./obs.sh docker
cd ~/Code/intraday-liquidity && q feed.q :5060 -day crash -speed 120
```

Then open http://localhost:3000/d/intraday-liquidity.

## Status

`mirror.py` runs, and every number in the paper comes from it. `q dump.q` passes all 100 tests on KDB-X 5.0, so q agrees with the mirror. The live stack has played the crash day end to end: 820 payments, and every balance, low point and alert equal to the offline run. It was then stopped mid-day and restarted from the log, with the same result.
