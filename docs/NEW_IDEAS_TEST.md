# New ideas test: volume profile and the remaining ICT concepts

## Plan (written 2026-12-30, before any result was calculated)

**Data, trade rules, costs and random comparison** are the same as in `DIRECTION_TEST.md`: XAUUSD, July 2021 to December 2024, enter at the next open, stop 2 and target 3 average ranges, exit after 48 candles, $0.30 cost, 2,000 sets of random entries. 2025 and 2026 stay closed unless a setup passes.

All times are broker time (New York + 7 hours). Every rule works the same way for falling prices.

| # | Setup | Exact rule | Trade direction |
|---|---|---|---|
| 1 | Breaker | An order block that price closed through turns around. First touch by a candle that does not close beyond it | The new direction |
| 2 | Inverse gap | A fair value gap that price closed through turns around. First touch by a candle that does not close beyond it | The new direction |
| 3 | Consequent encroachment | First candle that reaches the middle of an open gap and does not close beyond the gap | Gap direction |
| 4 | Judas swing | Asian range is 02:00 to 10:00. Between 10:00 and 15:00 price goes past one side, then a candle closes back inside. Void if both sides were passed first | Away from the side passed |
| 5 | Power of 3 | After a Judas swing, the first close beyond the opposite side before 23:00 | With that close |
| 6 | Turtle Soup | A candle passes the high of the 20 candles before it, that high is at least 4 candles old, and the candle closes back below it | Reversal |
| 7 | Silver Bullet | The first gap completed in the hours 10, 17 or 21 (03, 10 and 14 New York). First touch in the same hour that does not close beyond it | Gap direction |
| 8 | Opening gap | First candle of the day, when the open is at least half an average range from the previous close | Towards the previous close |
| 9 | Value area return | The day opens outside the previous day's value area. First close back inside it | Into the value area |
| 10 | Point of control | First candle of the day that reaches the previous day's point of control and closes on the side it opened on | Back to that side |
| 11 | 20-day range (IPDA) | A candle passes the high of the last 20 finished days and closes back below it, first time that day | Reversal |

**Volume profile:** the previous trading day's M5 candles, each candle's tick volume spread evenly from its low to its high over 100 price steps. The point of control is the busiest step. The value area grows from it to the busier neighbour until it holds 70%.

**Not tested:** SMT divergence. It needs silver prices for the same years, which are not available here.

**Timeframes:** M5 and M15. That makes 22 tests, about one of which would beat random by luck alone.

**Pass rules**
1. At least 100 trades, average above zero after costs, and better than random with p < 0.05.
2. Only for those that pass: the same on 2025 and 2026, at least 50 trades, p < 0.05 divided by the number being confirmed.

A feature that fails is still drawn if it is useful for reading the chart, but it is not used in any score and is not described as an entry.

## Results (2026-12-30)

**No setup passed.** 2025 and 2026 were not tested and stay available.

Results are in R: 1 R is the amount risked. "p" is the chance that random entries do at least as well.

| Timeframe | Setup | Trades | Winners | Before costs | After $0.30 | Random entries | p |
|---|---|---|---|---|---|---|---|
| M5 | 1 Breaker | 3,950 | 41.2% | +0.010 | -0.123 | -0.128 | 0.3818 |
| M5 | 2 Inverse gap | 11,357 | 41.1% | +0.001 | -0.142 | -0.143 | 0.4618 |
| M5 | 3 Middle of gap (CE) | 11,535 | 41.3% | +0.008 | -0.134 | -0.145 | 0.1614 |
| M5 | 4 Judas swing | 679 | 39.0% | -0.030 | -0.158 | -0.123 | 0.7711 |
| M5 | 5 Power of 3 | 294 | 39.5% | -0.032 | -0.125 | -0.098 | 0.6552 |
| M5 | 6 Turtle Soup | 5,628 | 40.2% | -0.020 | -0.170 | -0.155 | 0.8276 |
| M5 | 7 Silver Bullet | 1,250 | 42.2% | +0.003 | -0.105 | -0.116 | 0.3593 |
| M5 | 8 Opening gap | 533 | 39.0% | -0.029 | -0.259 | -0.251 | 0.5502 |
| M5 | 9 Value area return | 294 | 38.8% | -0.066 | -0.237 | -0.177 | 0.8026 |
| M5 | 10 Point of control | 328 | 42.4% | +0.059 | -0.124 | -0.168 | 0.2479 |
| M5 | 11 20-day range | 188 | 36.7% | -0.092 | -0.204 | -0.182 | 0.5997 |
| M15 | 1 Breaker | 1,413 | 40.7% | -0.015 | -0.083 | -0.077 | 0.5877 |
| M15 | 2 Inverse gap | 3,864 | 39.3% | -0.041 | -0.113 | -0.086 | 0.9300 |
| M15 | 3 Middle of gap (CE) | 3,889 | 41.8% | +0.008 | -0.064 | -0.080 | 0.1814 |
| M15 | 4 Judas swing | 648 | 37.0% | -0.077 | -0.162 | -0.084 | 0.9490 |
| M15 | 5 Power of 3 | 271 | 38.0% | -0.063 | -0.123 | -0.064 | 0.7991 |
| M15 | 6 Turtle Soup | 2,009 | 40.3% | -0.024 | -0.104 | -0.094 | 0.6577 |
| M15 | 7 Silver Bullet | 460 | 43.7% | +0.036 | -0.026 | -0.075 | 0.1634 |
| M15 | 8 Opening gap | 211 | 37.4% | -0.081 | -0.173 | -0.107 | 0.7871 |
| M15 | 9 Value area return | 278 | 37.1% | -0.075 | -0.166 | -0.096 | 0.8301 |
| M15 | 10 Point of control | 314 | 41.4% | +0.027 | -0.068 | -0.094 | 0.3373 |
| M15 | 11 20-day range | 171 | 34.5% | -0.149 | -0.216 | -0.124 | 0.8521 |

What this shows:
- All 22 lost money after costs, and none beat random entries. The lowest p was 0.161.
- The best result, Silver Bullet on M15 (-0.026 R after costs), could easily be luck (p = 0.163).
- With the 54 earlier tests, 76 setups have now been tried on these years. None passed.

Checks on the test:
- Judas swing, Power of 3, Turtle Soup and Silver Bullet were recalculated from the written rules on every candle, inverse gaps on the first 60,001 candles and the volume profile on 547 days, each on M5 and M15: 0 differences.
- Breakers and the middle-of-gap signal were not recalculated separately. Opening gap, value area, point of control and 20-day signals exist only in the Python script.
- A cheating setup that sees the future passed clearly (+0.54 and +0.58 R).

Limits: one definition of each idea, one stop, target and time limit, gold only. Volume is tick volume, the number of price changes, because spot gold has no central volume. It does not cover trades chosen by eye.

Scripts: 15 and 16 in `Research/DirectionTest`, together with 1, 2 and 4.
