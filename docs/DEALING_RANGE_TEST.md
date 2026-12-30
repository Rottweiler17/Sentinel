# Dealing range test: do order blocks, gaps and OTE work better on the "right" side?

## Plan (written 2026-12-30, before any result was calculated)

The idea to test: buy only in discount, sell only in premium.

**Data, trade rules, costs and random comparison** are the same as in `DIRECTION_TEST.md`: XAUUSD, July 2021 to December 2024, enter at the next open, stop 2 and target 3 average ranges, exit after 48 candles, $0.30 cost, 2,000 sets of random entries. 2025 and 2026 stay closed unless a setup passes.

**Where price is:** the close of the signal candle against the middle of the dealing range at that close. No active range means no trade. "Right side" is a bullish zone in discount or a bearish zone in premium. "Wrong side" is the opposite.

| # | Setup | Trade direction |
|---|---|---|
| 1 | First touch of an order block, right side | Block direction |
| 2 | First touch of a fair value gap, right side | Gap direction |
| 3 | Setup 1, only when the range points the same way | Block direction |
| 4 | Setup 2, only when the range points the same way | Gap direction |
| 5 | First candle of each range that reaches the OTE zone and does not close beyond it | Range direction |
| 6 | First touch of a block or gap, in the range's direction, by a candle that reaches the OTE zone and does not close beyond it | Range direction |

The OTE zone is the one known before the signal candle opened. Timeframes: M5, M15 and H1. That makes 18 tests.

**Pass rules**
1. At least 100 trades, average above zero after costs, and better than random with p < 0.05. By luck alone, about one of 18 would beat random.
2. Only for those that pass: the same on 2025 and 2026, at least 50 trades, p < 0.05 divided by the number being confirmed.

**Direct comparison:** right side against wrong side, for blocks and gaps on each timeframe (6 comparisons). Resampled by day. It counts as a real difference only with p < 0.05 / 6 = 0.0083.

## Results (2026-12-30)

**No setup passed, and being on the right side made no proven difference.** The 2025 to 2026 period was not tested and stays available.

Results are in R: 1 R is the amount risked. "p" is the chance that random entries do at least as well.

| Timeframe | Setup | Trades | Winners | Before costs | After $0.30 | Random entries | p |
|---|---|---|---|---|---|---|---|
| M5 | 1 Block, right side | 4,343 | 40.6% | -0.008 | -0.149 | -0.147 | 0.5367 |
| M5 | 2 Gap, right side | 7,291 | 41.4% | +0.010 | -0.129 | -0.149 | 0.0830 |
| M5 | 3 Block, right side + range | 2,528 | 39.5% | -0.036 | -0.183 | -0.152 | 0.9205 |
| M5 | 4 Gap, right side + range | 2,644 | 40.6% | -0.011 | -0.156 | -0.148 | 0.6347 |
| M5 | 5 First reach of OTE | 5,859 | 40.6% | -0.002 | -0.153 | -0.155 | 0.4568 |
| M5 | 6 OTE with block or gap | 3,437 | 40.1% | -0.015 | -0.164 | -0.148 | 0.7891 |
| M5 | Block, wrong side (comparison) | 800 | 36.6% | -0.093 | -0.247 | -0.150 | 0.9925 |
| M5 | Gap, wrong side (comparison) | 9,760 | 41.5% | +0.013 | -0.129 | -0.138 | 0.2139 |
| M15 | 1 Block, right side | 1,492 | 38.7% | -0.065 | -0.139 | -0.086 | 0.9630 |
| M15 | 2 Gap, right side | 2,372 | 40.9% | -0.028 | -0.099 | -0.085 | 0.7401 |
| M15 | 3 Block, right side + range | 879 | 37.0% | -0.097 | -0.173 | -0.096 | 0.9805 |
| M15 | 4 Gap, right side + range | 855 | 37.3% | -0.086 | -0.162 | -0.092 | 0.9595 |
| M15 | 5 First reach of OTE | 2,005 | 40.4% | -0.014 | -0.092 | -0.089 | 0.5512 |
| M15 | 6 OTE with block or gap | 1,218 | 38.9% | -0.045 | -0.122 | -0.094 | 0.8186 |
| M15 | Block, wrong side (comparison) | 348 | 39.4% | -0.052 | -0.129 | -0.096 | 0.6877 |
| M15 | Gap, wrong side (comparison) | 3,209 | 42.2% | +0.022 | -0.050 | -0.079 | 0.0780 |
| H1 | 1 Block, right side | 368 | 38.3% | -0.059 | -0.094 | -0.023 | 0.8651 |
| H1 | 2 Gap, right side | 606 | 39.9% | -0.019 | -0.053 | -0.068 | 0.3828 |
| H1 | 3 Block, right side + range | 193 | 37.8% | -0.066 | -0.101 | -0.026 | 0.8181 |
| H1 | 4 Gap, right side + range | 208 | 37.5% | -0.089 | -0.125 | -0.020 | 0.8966 |
| H1 | 5 First reach of OTE | 505 | 40.4% | -0.002 | -0.038 | +0.006 | 0.7981 |
| H1 | 6 OTE with block or gap | 309 | 38.8% | -0.050 | -0.085 | -0.028 | 0.8016 |
| H1 | Block, wrong side (comparison) | 98 | 31.6% | -0.208 | -0.245 | +0.038 | 0.9940 |
| H1 | Gap, wrong side (comparison) | 834 | 40.2% | -0.011 | -0.044 | -0.000 | 0.8616 |

Right side minus wrong side, after costs:

| Timeframe | Zone | Difference (R) | 95% range | p (0.0083 needed) |
|---|---|---|---|---|
| M5 | Blocks | +0.098 | +0.010 to +0.185 | 0.0262 |
| M5 | Gaps | -0.000 | -0.042 to +0.040 | 0.9634 |
| M15 | Blocks | -0.010 | -0.153 to +0.129 | 0.8734 |
| M15 | Gaps | -0.049 | -0.118 to +0.020 | 0.1592 |
| H1 | Blocks | +0.151 | -0.114 to +0.405 | 0.2490 |
| H1 | Gaps | -0.009 | -0.150 to +0.128 | 0.8932 |

What this shows:
- All 18 setups lost money after costs, and none beat random entries. The lowest p was 0.083.
- M5 order blocks did less badly on the right side than on the wrong side (+0.098 R). That is not strong enough with six comparisons, and the right side still lost 0.149 R per trade, the same as random entries.
- Adding the range direction (setups 3 and 4) or OTE (5 and 6) did not help.

Checks on the test: the six signals were recalculated separately on all 546,635 candles with 0 differences. A cheating setup that sees the future passed clearly (+0.51 to +0.57 R). Of 120 random setups, 13 had p below 0.05 where about 6 are expected, so this test is somewhat too easy to pass. That makes the failures more convincing, not less.

Limits: one definition of the dealing range, one stop, target and time limit, gold only. The same years were used for the earlier 36 tests. It does not cover ranges drawn by eye or from a higher timeframe.

Scripts: 12 and 13 in `Research/DirectionTest`, together with 1, 2 and 4.
