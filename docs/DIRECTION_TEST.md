# Direction test: do Sentinel's signals beat random entries?

## Plan (written 2026-12-30, before any result was calculated)

**Data:** XAUUSD M1, 1 July 2021 to 11 December 2026 (`Range Hedge Bot/data/XAUUSD_M1_2020-present.csv`), converted from UTC to broker time (GMT+2, GMT+3 in US summer time). Read only.

- **Explore:** July 2021 to December 2024.
- **Confirm:** January 2025 to 11 December 2026, looked at once. October to December 2026 was partly seen before in earlier checks, so it is not fully fresh.

**Signals** come from Sentinel's own engines, unchanged, on closed candles. "Trend" is the external structure trend. Every setup works both ways, up and down.

| # | Setup | Trade direction |
|---|---|---|
| 1 | BOS | With the break |
| 2 | CHOCH | With the break |
| 3 | Liquidity sweep | Away from the sweep |
| 4 | Liquidity sweep, only when that agrees with the trend | Away from the sweep |
| 5 | First touch of an order block that does not close through it | Block direction |
| 6 | Setup 5, only with the trend | Block direction |
| 7 | First touch of a fair value gap that does not close through it | Gap direction |
| 8 | Setup 7, only with the trend | Gap direction |
| 9 | Sweep, then a CHOCH the same way within 12 candles | With the CHOCH |
| 10 | Setup 9, then first touch of the order block that CHOCH made, within 48 candles | Block direction |
| 11 | BOS with trend strength 60 or more, in the New York or London/New York session | With the break |
| 12 | Decision label turns favourable or high agreement | With the trend |

**Timeframes:** M5, M15 and H1. That makes 36 tests.

**Trade rules, the same everywhere:**
- Enter at the open of the next candle. Skip if the market closes in between.
- Stop 2 times and target 3 times the average range of the last 20 candles. Exit after 48 candles if neither is hit.
- M1 prices decide which was hit first. If both fall in one minute, count the stop. A gap past the stop is filled at the worse price.
- Cost $0.30 per ounce for each complete trade (spread and slippage). $0 and $0.15 are shown for comparison only.
- One open trade per setup at a time.

**Random comparison:** 2,000 sets of random entries, each with the same number of trades, same directions, same months and same hours of day as the setup. This removes gold's long rise and the time of day as explanations.

**Pass rules:**
1. Explore: at least 100 trades, average result above zero after costs, and better than random (p < 0.05).
2. Confirm, only for those that pass step 1: at least 50 trades, average above zero after costs, and better than random with p < 0.05 divided by the number of setups being confirmed.

By luck alone, about two of 36 tests would beat random in step 1. Step 2 exists to remove those.

**Checks on the test itself:** a second, separate simulator must agree on a sample of trades; a deliberately cheating setup that sees the future must pass; and setups of pure random entries must not.

## Results (2026-12-30)

**No setup passed step 1, so there is nothing to confirm.** The 2025 to 2026 period was not tested and stays available for a future idea.

Results are in R: 1 R is the amount risked, the distance to the stop. "p" is the chance that random entries do at least as well.

| Timeframe | Setup | Trades | Winners | Before costs | After $0.30 | Random entries | p |
|---|---|---|---|---|---|---|---|
| M5 | 1 BOS | 4,561 | 40.2% | -0.017 | -0.170 | -0.130 | 0.990 |
| M5 | 2 CHOCH | 5,246 | 40.9% | +0.003 | -0.151 | -0.138 | 0.789 |
| M5 | 3 Sweep | 7,761 | 40.1% | -0.020 | -0.164 | -0.154 | 0.786 |
| M5 | 4 Sweep+trend | 2,532 | 40.6% | -0.009 | -0.158 | -0.157 | 0.526 |
| M5 | 5 OB touch | 4,988 | 39.9% | -0.023 | -0.165 | -0.146 | 0.871 |
| M5 | 6 OB touch+trend | 3,260 | 38.4% | -0.060 | -0.207 | -0.148 | 0.999 |
| M5 | 7 FVG touch | 12,288 | 41.3% | +0.007 | -0.135 | -0.142 | 0.230 |
| M5 | 8 FVG touch+trend | 10,023 | 41.0% | -0.001 | -0.142 | -0.138 | 0.639 |
| M5 | 9 Sweep, CHOCH | 1,397 | 40.7% | -0.011 | -0.156 | -0.126 | 0.825 |
| M5 | 10 Sweep, CHOCH, OB | 692 | 36.1% | -0.118 | -0.253 | -0.148 | 0.994 |
| M5 | 11 Strong BOS NY | 946 | 40.9% | -0.031 | -0.135 | -0.081 | 0.934 |
| M5 | 12 Decision favourable | 7,883 | 39.9% | -0.017 | -0.182 | -0.156 | 0.978 |
| M15 | 1 BOS | 1,612 | 40.1% | -0.012 | -0.094 | -0.074 | 0.753 |
| M15 | 2 CHOCH | 1,814 | 40.0% | -0.019 | -0.100 | -0.077 | 0.798 |
| M15 | 3 Sweep | 2,692 | 40.3% | -0.025 | -0.102 | -0.092 | 0.671 |
| M15 | 4 Sweep+trend | 914 | 39.5% | -0.027 | -0.107 | -0.081 | 0.738 |
| M15 | 5 OB touch | 1,796 | 38.9% | -0.061 | -0.135 | -0.090 | 0.958 |
| M15 | 6 OB touch+trend | 1,226 | 37.9% | -0.076 | -0.152 | -0.099 | 0.947 |
| M15 | 7 FVG touch | 4,109 | 42.0% | +0.010 | -0.062 | -0.080 | 0.146 |
| M15 | 8 FVG touch+trend | 3,357 | 41.5% | +0.012 | -0.060 | -0.080 | 0.157 |
| M15 | 9 Sweep, CHOCH | 532 | 38.3% | -0.053 | -0.131 | -0.075 | 0.878 |
| M15 | 10 Sweep, CHOCH, OB | 259 | 42.1% | -0.018 | -0.091 | -0.093 | 0.486 |
| M15 | 11 Strong BOS NY | 390 | 42.8% | +0.017 | -0.040 | -0.030 | 0.578 |
| M15 | 12 Decision favourable | 2,981 | 40.3% | -0.002 | -0.091 | -0.091 | 0.511 |
| H1 | 1 BOS | 407 | 38.8% | -0.032 | -0.067 | +0.023 | 0.938 |
| H1 | 2 CHOCH | 414 | 39.1% | -0.025 | -0.060 | -0.059 | 0.521 |
| H1 | 3 Sweep | 678 | 42.5% | +0.034 | -0.001 | -0.035 | 0.222 |
| H1 | 4 Sweep+trend | 229 | 44.1% | +0.075 | +0.039 | +0.031 | 0.470 |
| H1 | 5 OB touch | 447 | 36.5% | -0.100 | -0.135 | -0.010 | 0.987 |
| H1 | 6 OB touch+trend | 283 | 34.6% | -0.142 | -0.178 | -0.002 | 0.995 |
| H1 | 7 FVG touch | 1,040 | 39.2% | -0.038 | -0.071 | -0.022 | 0.908 |
| H1 | 8 FVG touch+trend | 842 | 38.7% | -0.046 | -0.080 | -0.002 | 0.975 |
| H1 | 9 Sweep, CHOCH | 113 | 38.1% | -0.041 | -0.077 | -0.085 | 0.472 |
| H1 | 10 Sweep, CHOCH, OB | 60 | 30.0% | -0.232 | -0.268 | -0.081 | 0.885 |
| H1 | 11 Strong BOS NY | 131 | 43.5% | +0.065 | +0.029 | +0.062 | 0.618 |
| H1 | 12 Decision favourable | 880 | 39.4% | -0.024 | -0.062 | -0.008 | 0.902 |

What this shows:
- No setup beat random entries. The lowest p was 0.146, and 0.05 was needed.
- Before costs, most results are close to zero. On M5 the $0.30 cost is about 0.15 R per trade, which decides the outcome.
- Two H1 setups (4 and 11) were slightly above zero after costs, but random entries did about as well, because gold was rising.
- Order block touches were among the weakest on every timeframe. This was seen only after looking, so trading the opposite way would be a new idea that needs its own test.

Checks on the test: the second simulator agreed on all 15,000 sampled trades; the cheating setup passed clearly (+0.54 to +0.59 R); of 120 purely random setups, 9 had p below 0.05 where about 6 are expected.

Limits: one stop, target and time limit; 12 setups; gold only. It does not prove that no setup could work, and it does not cover setups chosen by eye. Random entries can overlap each other, setup trades cannot.

## Side finding: what does hold up

**The Decision label does point to more active hours.** In 2021 to 2024 on M5, the next hour's range was 1.63 times as large after "favourable" or "high agreement" as at other times (1.56 to 1.71 in each year). Compared with the same hour of day it was 1.11 times as large. (An earlier version of this page said 1.24. That average gave rare hours as much weight as common ones.) It says how much price may move, not which way.

**Two session scores are wrong.** They were measured on the three-month file, whose clock turned out to shift by two hours between October and November. Measured again on 2021 to 2024, with the busiest session as 100:

| Session | In the code | Measured now |
|---|---|---|
| London/New York overlap | 100 | 100 |
| New York | 65 | 53 |
| London | 50 | 52 |
| Asian | 60 | 40 |
| Sydney | 25 | 31 |
| Outside all sessions | 35 | 27 |

The code was corrected later the same day; see "Activity guide" in `PROJECT_STATUS_AUDIT.md`. The test above used the old values, which affects setup 12 only.

Scripts: `Research/DirectionTest`. They expect the price files in the working folder.
