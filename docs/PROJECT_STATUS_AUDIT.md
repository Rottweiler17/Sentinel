# Project SENTINEL: Status Audit

- **Date:** 2026-12-22
- **Branch / commit audited:** `validation` @ `ad43386` (clean, in sync with `origin/validation`)
- **Scope:** source, specs, tests and deployed copy. No source code was changed.

## Update: Structure fixes (2026-12-22)

The findings below describe commit `ad43386`. These have since been fixed in the working tree:

| Finding | Status |
|---|---|
| S1-S11 (Structure engine) | Fixed. 20 of 20 tests pass in MT5 (build 6380, isolated terminal) |
| V1 (layer toggle leaves drawings) | Fixed. 60 objects, 0 after toggling off, 60 after toggling on |
| Misleading quality percentage | Removed; the panel shows real totals |
| Missing `previousCandle`, `point`, symbol, timeframe, tick volume | Filled in |

Sections 2 to 9 are the original audit and are kept as a record. Everything they list has since been repaired, except the limits under [Known limits](#known-limits-2026-12-30).

**Checked on real XAUUSD prices** (81,434 M1 candles, 1 Oct to 21 Dec 2026, offline MT5):

| Check | Result |
|---|---|
| Independent Python version of the rules, 16,287 M5 and 1,357 H1 candles | 0 differences in major swings, minor counts, breaks, break levels |
| Candle-by-candle feed against a fresh load, last 4,000 minutes | 23 comparisons, 0 differences on M5 or H1 |
| M5 breaks found | 383 BOS, 384 CHOCH |
| H1 breaks found | 30 BOS, 29 CHOCH |

This shows the code follows the rules below. It does not show that the rules match how a trader would mark the chart. BOS and CHOCH are about equal in number, so the direction flips on about half of all breaks.

**Not yet done for Structure:** Strategy Tester, a live broker connection, and precision/recall against hand-labelled swings.

### Seven modules repaired (2026-12-23)

Data, Context, Zone, Volume, OrderFlow, Feature and Decision now compile with 0 errors. All 16 engines and modules compile. None of the seven is connected to the app yet.

| Module | What was wrong besides the compile errors | Now |
|---|---|---|
| Data | Forming candle not refreshed; history cut to 10 candles on each new bar; bad ticks republished; snapshots not numbered | Fixed |
| Zone | Could never create a zone (1 pip high, 2 required); touches and breaks were not saved | One zone per swing, 2 pips high; a candle close breaks it |
| Volume | Read the last trade's volume, normally 0 on FX and gold | Uses each closed candle once, against the 20 before it |
| OrderFlow | A volume spike in a downtrend reported buying pressure | Up and down mirror each other |
| Context | New contexts could hold leftover memory values | Cleared first |
| Decision | Shared a class name with the Confluence engine, so both could not be used together | Renamed to `CScoreAgreementCalculator` |

Evidence: `SentinelPipelineTests.mq5`, 21 of 21 pass in MT5. An independent Python version matched zones and volume on all 16,287 real XAUUSD M5 candles.

**Do not use the Decision or OrderFlow output for trading:**
- Decision describes how active and one-sided the market is. It does not predict direction (see "Decision scoring").
- OrderFlow is an estimate from trend and volume only. It does not measure buying and selling.
- Several confidence values are fixed numbers in the code (for example 75, 85 and 100).

### Decision scoring (2026-12-23)

The overall score is the plain average of four scores from 0 to 100:

| Score | How it is calculated |
|---|---|
| Trend | How many of the last 10 structure breaks went the current trend's way (8 of 10 = 80). 0 in a range |
| Volume | Average volume = 50, twice the average or more = 100 |
| Order flow | Gap between estimated buying and selling, so up and down score the same |
| Session | Usual activity: London/New York overlap 100, New York 55, London 50, Asian 40, Sydney 30, outside all sessions 25 (corrected 2026-12-30) |

- Session values now come from XAUUSD, July 2021 to December 2024. The first values came from a file whose clock shifts by two hours, so New York and Asian were too high.
- The results below were measured with the old values. For current results see "Activity guide".
- **Liquidity is not counted.** Its engine now works (see "Liquidity engine repaired"), but counting it lowered the rank correlation between the score and the next hour's price range from 0.308 to 0.251. `decisions.use_liquidity` switches it on.
- Labels use the thresholds that already existed (50, 60). They were not tuned to the results.

Result on 16,287 real XAUUSD M5 candles: unfavourable 7.3%, neutral 62.9%, favourable 22.3%, low agreement 1.1%, high agreement 6.4%. An independent Python version agreed on every candle.

What the labels are worth on that data, over the next hour:
- Average price range was $22.52 after "favourable" and $15.40 after "neutral". Part of this comes from the session, but it also held within each main session.
- Price moved the trend's way 48.8% of the time after "favourable" and 52.1% after "high agreement". That is about a coin flip.

Limits: order flow is built from trend and volume, so those two partly count twice. Confidence is still a fixed number.

**Effect on the app:** `trendStrength` was always 0 before. Market State now reports "trending" when it is 60 or more (45.5% of these candles), which feeds the app's confluence score. This reaches MT5 only after a new install.

### Liquidity engine repaired (2026-12-23)

Rules now:
1. Each major swing makes one level. A swing within 3 pips of the previous one on the same side strengthens that level instead of adding another.
2. Only closed candles count, each once. Every standing level is checked, not just the newest.
3. A wick through with a close back is a **sweep**. A close beyond **breaks** the level. Either way the level is finished.
4. One candle through several levels on one side is one sweep event.
5. A sweep influences the app's confluence score for 12 candles (`liquidity.sweep_memory_candles`), then stops. Before, it never stopped.
6. The chart arrow sits on the candle that made the sweep. Before, it followed the current candle and was invisible, because no arrow shape was set.
7. The score is how many of the last 10 finished levels were swept rather than broken.
8. At start-up the engine replays candles from the oldest swing it is given, so finished levels do not come back.

Also fixed: `liquidity.tolerance_pips` was read but never applied, and a finished level could stay listed as the nearest one.

Evidence on 16,287 real XAUUSD M5 candles: 1,751 levels, 861 swept, 819 broken, 71 still standing. An independent Python version agreed on every candle.

Known limits:
- (Improved on 2026-12-30, see "Reload gives the same result".) After a reload the engine only knows the last 20 swings. Over 21 simulated reloads, the recent sweep direction matched a continuous run on 98% of candles, but the score matched on only 78%.
- Pool confidence (85/90) and volume (500/1000) are still fixed numbers. Partial and complete sweeps are not implemented.

### Order Blocks and FVG repaired (2026-12-29)

Shared rules: only closed candles count, each once. At start-up both engines replay history. A gap or block is dropped after 500 candles (`fvg.max_age_candles`, `orderblock.max_age_candles`).

**Fair value gaps**
1. A gap is the space between candle 1 and candle 3 that they do not both cover, at least 10 points high (`fvg.min_gap_size_points`; $0.10 on gold).
2. The three candles must follow each other directly, so a jump over a market close is not a gap (timeframes below D1).
3. The deepest wick into the gap sets how much is filled. Touching the far edge finishes it.
4. Staying inside for several candles is one visit.
5. Strength is the gap height against the average range of the 20 candles before it.

**Order blocks**
1. Every structure break (BOS or CHOCH) looks for its starting candle. For a bullish break: find the lowest point between the broken high and the break, then take the last down candle at or before it. Bearish is the mirror image.
2. The block covers that candle and reaches to the turning point.
3. The move away needs a candle body at least as large as the average candle range (`orderblock.min_strength` 50). This replaces the volume spike, which the app never supplies.
4. A block ends in one of four ways: **used** (price returns to its middle), **broken** (a close through it), a third shallow visit, or old age.

**Drawing:** boxes sit at the real price and start at the real candle. Order blocks have thick borders, gaps thin ones, newest 10 of each. Press `O` and `F` to show them.

| 16,287 real XAUUSD M5 candles | Gaps | Order blocks |
|---|---|---|
| Found | 3,463 | 476 |
| Finished | 3,275 filled, 182 too old | 320 used, 57 broken, 95 third visit or too old |
| Still open at the end | 6 | 4 |
| Independent Python version | 0 differences | 0 differences |
| 21 simulated reloads, 14,187 candles compared | Identical | Different on 591 (4.2%), only by missing blocks |

**They do not predict direction on this data.** One hour later, price had moved the way of the side with more open zones 48.3% of the time for gaps and 47.3% for blocks. After the first touch of a zone it was 48.9% and 48.6%.

Known limits:
- (Fixed on 2026-12-30.) After a reload, blocks are only rebuilt from the breaks Structure still lists (newest 10 BOS and 10 CHOCH).
- At least one gap was open on 99.9% of candles and one block on 97.9%. The ICT checklist only asks whether one exists, so those two checks are almost always ticked and mean little.
- Gaps and blocks agree with the structure trend about 64% of the time, so the app's confluence score partly counts the trend again.
- Both engines read candle history from MT5 to catch up, as Structure and Liquidity do. The Phase 14 document says FVG never does this.
- Zone confidence is now 0, meaning not measured. The confluence weights and confidence (0.82, 0.78) are still fixed numbers.
- The rules are common definitions chosen for this project, not market facts.

### Activity guide (2026-12-30)

The developer panel now shows **QUIET**, **NORMAL** or **ACTIVE** for the last closed candle, with the four scores behind it. It says how much price may move, not which way. Code: `Framework/Decisions/ActivityGuide.mqh`.

| Level | Rule |
|---|---|
| ACTIVE | Overall Decision score of 50 or more |
| QUIET | Below 30 |
| NORMAL | Everything between |

- The thresholds already existed and were not tuned.
- The guide uses its own copy of the data. Writing volume and order flow into the shared context would have changed the app's confluence score.
- `context.decisions` still holds the confluence result, as before.

Next hour's range on XAUUSD, where 1.00 is the average (H1: next four hours):

| | QUIET | NORMAL | ACTIVE | ACTIVE against other candles in the same hour of day |
|---|---|---|---|---|
| M5, all years | 0.78 | 0.88 | 1.52 | 1.12 times to 2024, 1.16 after |
| M15, all years | 0.72 | 0.87 | 1.54 | 1.21 times to 2024, 1.28 after |
| H1, all years | 0.87 | 0.93 | 1.28 | 1.13 times to 2024, 1.09 after |

- The order quiet, normal, active held in every year from 2021 to 2026 on M5 and M15. On H1 it failed in 2025.
- **Most of the effect is the time of day.** Beyond that, ACTIVE adds roughly 10 to 30% on M5 and M15.
- The corrected session scores raised the rank correlation with the next hour's range on M5 from 0.354 to 0.404 in 2021 to 2024, the years they were measured on. In 2025 and 2026 there was no gain (0.302 and 0.300).
- 2025 and 2026 were used here for price range only. No direction result was calculated on them.

Evidence: an independent Python version agreed on every candle (385,717 M5, 128,689 M15, 32,229 H1). The app on a gold chart showed the right level and scores in all three cases tried, one per level. On a symbol other than gold the panel says the guide was not measured there.

#### New prices, 14 to 30 December 2026

These 12 trading days came after all earlier measurements. The rule was set before looking: pass only if QUIET < NORMAL < ACTIVE.

| | QUIET | NORMAL | ACTIVE | Result | ACTIVE against the same hour of day |
|---|---|---|---|---|---|
| M5 | 0.91 | 0.94 | 1.33 | Pass | 1.08 times |
| M15 | 0.84 | 0.94 | 1.37 | Pass | 0.98 times |
| H1 | 1.02 | 0.98 | 1.04 | **Fail** | 0.77 times |

- ACTIVE moved more than the other candles on 12 of 12 days, on both M5 and M15. On H1 it did so on 6 of 12.
- QUIET was too close to NORMAL to tell apart (95% range of the ratio: 0.82 to 1.14 on M5).
- On M15 and H1, ACTIVE added nothing beyond the hour of day. Twelve days are too few to settle that.
- The panel therefore shows a level on M5 and M15 only. On every other timeframe it says DO NOT USE ON THIS TIMEFRAME.

### Old phase tests (2026-12-30)

All 18 test files that did not compile now do. All 45 compile targets have 0 errors. `Apps/SentinelTests/SentinelFrameworkTests.mq5` runs 19 of them; the four Phase 15 to 18 demos only print text and are compiled, not run.

- Cause: most used pointers to structs, which MQL5 does not allow. The engines had been converted earlier, the tests had not.
- Bug found and fixed: `CObjectPool.Release` never returned an object, and `Capacity` reported double. No engine or app code uses this class.
- Three tests expected old behaviour (UTC session hours, volume per tick, no chart history) and were updated.
- Four checks could never fail (`>= 0`). Two now require at least one event, two were removed.

These tests are mostly shallow: they show that the engines start, connect and return values, not that the values are right. The structure (23) and module (64) tests do that.

### Activity alert (2026-12-30)

An MT5 pop-up when the activity guide changes to ACTIVE on a closed candle. Gold only, M5 and M15 only. It says price may move more, not which way. Code: `Framework/Decisions/ActivityAlert.mqh`.

- `InpAlertOnActive` turns it on or off (on by default). `InpAlertWaitMinutes` is the shortest time between two pop-ups (60 by default, 0 for every change).
- Loading the indicator while the market is already ACTIVE stays silent. Reloading or changing timeframe restarts the waiting time.

How often it would have fired, July 2021 to December 2026:

| Waiting time | M5, per day | M15, per day |
|---|---|---|
| None | 11.7 | 4.3 |
| 60 minutes (default) | 7.1 | 3.7 |
| 120 minutes | 5.3 | 3.1 |

The range of the hour after an alert was 1.13 times the average on M5 and 1.29 times on M15 with the default setting. Part of that is the time of day, so the alert is a modest hint, not a strong one.

Checked by replaying real M5 candles as ticks in an isolated MT5: 80 of 80 candles had the expected score and 9 of 9 alerts fired on the expected candle. M15 was only checked for being switched on, not for a full alert.

### Dealing range, premium, discount and OTE (2026-12-30)

A chart layer, off by default. Press `D` to show it. The panel always lists the numbers. Code: `Engines/DealingRange`.

1. Each structure break (BOS or CHOCH) starts a new range. For a rising break it runs from the lowest point between the broken high and the break, up to the highest point since. Falling breaks are the mirror image.
2. The range stretches when price goes further. A wick back through the start keeps it. A close through the start ends it, and there is no range until the next break.
3. Equilibrium is the middle. Below it is discount, above it is premium.
4. OTE is the zone where 61.8% to 79% of the move has been given back.
5. Only closed candles change the range, so the zones move as new highs or lows close.

It describes where price is. No score, activity level or other engine uses it, and **it did not help predict direction** when tested on 2021 to 2024 (see `DEALING_RANGE_TEST.md`).

| 16,287 real XAUUSD M5 candles | |
|---|---|
| Structure breaks | 767 |
| A range was active | 95.7% of candles |
| Ended by a close through the start | 55 |
| Close in premium / in OTE, while active | 45.1% / 8.0% |
| Independent Python version | 0 differences |
| 21 simulated reloads, 14,187 candles compared | 0 differences |

ICT rules differ between teachers. These are common choices made for this project, not market facts.

### App, Session, Market State, Confluence and ICT (2026-12-30)

| Finding | Now |
|---|---|
| V2 session drawing at a made-up time | Real session start, plus the previous day's high and low. Key `E` |
| V3 startup log always "[OK]" | Real result and measured time per engine. A failed engine stops the app |
| V4 clicking a candle showed nothing | The panel shows its prices and the marks on it. Click it again to close |
| V5 replay controller did nothing | Removed. An indicator cannot pause or speed up MT5; the Strategy Tester's own visual mode does that |
| V6 invented FPS and memory | Removed. Tick time, drawing time, slowest tick and memory are measured |
| Panel stayed after removal | Cleared |
| Previous day, week and month from ticks since loading | Read from MT5's own daily, weekly and monthly candles. 0 means not known yet |
| "Volatility" from spread | Average range of the last 14 closed candles against the last 100 |
| Market State confidence fixed at 85 | Removed, nothing measured it |
| Confluence: London, New York and high volume always bullish | They have no direction, so they no longer count |
| Confluence: one trend counted three times | Market State and Order Flow are worked out from the structure trend, so only Structure counts |
| Confluence: fixed confidence numbers | Trend strength, sweep strength, or how clear the majority of blocks or gaps is |
| ICT checklist never ran | Runs on each tick and is shown in the panel |
| ICT "structure shift" passed for any trend | Needs a CHOCH that no BOS has followed yet |
| ICT counted zones of the opposite direction | Only those that match the trend |
| ICT overlap session counted as closed | Counts as London and New York |
| ICT "decision score" repeated the confluence | Replaced by: price is on the discount side of a rising range, or the premium side of a falling one |
| Fixed confidence in Features, Liquidity, Order Flow and Zones | Feature and decision confidence now means the share of modules that delivered data. The others are removed. The app uses none of them |
| Event queue delivered only the newest event | Delivers all, oldest first (unused by the app) |

- **Found by the real timings:** 17.3 of 17.5 ms per tick went into redrawing 87 objects that had not moved. Only changed objects are sent now: 0.75 ms. One measurement each, offline chart, all layers on.
- **Volatility limits:** HIGH from 1.5 and LOW up to 0.5 were already in the settings. On gold from July 2021 on, that marks 10.9% and 7.9% of M5 candles, 10.1% and 3.0% on M15.
- **The checklist is a description.** None of the 54 direction ideas tested so far passed, so "7 of 8 present" says nothing about where price goes.
- **Tests:** 45 of 45 targets compile, structure 23 of 23, modules 79 of 79 (14f and 59 to 72 are new), framework 19 of 19. App checked on M5 and H1: levels equal MT5's, click, key `E`, and removal.

### Reload gives the same result as running on (2026-12-30)

At start the app now walks up to 3,000 old candles through Structure, Liquidity and Order Blocks together, one at a time (`Framework/Context/HistoryReplay.mqh`). Before, Liquidity and Order Blocks started from the newest 20 swings and 20 breaks only.

22 simulated reloads on real gold M5 candles, 12,687 candles compared with a run that never stopped:

| Candles that differ | Before | Now |
|---|---|---|
| Trend and trend strength | 0 | 0 |
| Order blocks | 416 | 0 |
| Recent sweep direction | 264 | 23 |
| Liquidity score | 3,106 | 226 |
| Nearest level above / below | 471 / 649 | 63 / 12 |
| Latest sweep | 907 | 57 |
| Number of standing levels | all | all |

What is left comes from levels older than 3,000 candles. Start-up took 47 ms at most in that test and the app's first tick 65 ms.

### ICT models and volume profile (2026-12-30)

New engine `Engines/ICTModels`, volume profile in `Engines/Volume/VolumeProfile.mqh`, drawing in `Visualization/ICTModelOverlay.mqh`. Both layers are off at start.

| Key | Shows |
|---|---|
| `M` | Breakers, inverse gaps, Asian range, Judas swing, Power of 3 expansion, Turtle Soup, Silver Bullet gap, unfilled new day and new week gaps, 20-day high and low |
| `V` | Previous day's point of control and value area |
| `F` | Gaps as before, now with the middle line (consequent encroachment) |

**They are descriptions, not entries.** None beat random entries on 2021 to 2024 (`NEW_IDEAS_TEST.md`, which also holds the exact rules). No score and no alert uses them.

- Time-of-day models work on M1 to H1, in broker hours.
- Only the newest three breakers and three inverse gaps are drawn. The panel shows the full counts.
- A block or gap created and removed while the terminal was offline is missed until the next reload.
- **Tests:** 46 of 46 targets compile, structure 23 of 23, modules 96 of 96 (73 to 89 are new), framework 19 of 19. App checked on M5, M15 and H1: levels equal MT5's daily candles, both keys, and removal.
- The first tick now takes about 100 ms, later ticks 0.3 ms or less.

### Known limits (2026-12-30)

- **Order Flow** is an estimate from the trend and volume spikes. MT5 candles do not separate buying from selling, so it adds no independent information.
- **Volume profile** uses tick volume (number of price changes). Spot gold has no central traded volume.
- **SMT divergence** is not built: it needs a second market, such as silver.
- **Session hours** assume broker time GMT+2, or GMT+3 in the US summer.
- **After a reload**, liquidity levels older than 3,000 candles are missing (see above).

### Structure rules now implemented
1. Only closed candles are used. History and live candles go through the same code.
2. A swing needs `swing_length` closed candles on each side. Of equal highs or lows, the newest counts.
3. A swing is **major** if it exceeds the last major swing on its own side, or is at least `2 x swing_length` candles after it. Otherwise it is minor.
4. A break needs a candle **close** beyond the latest major swing. Each swing can break once.
5. A break with the current direction is BOS; against it is CHOCH, which reverses the direction. The first break ever seen is reported as BOS.
6. The trend shows as a **range** after two major highs and two major lows form without a break.

Rules 3, 5 and 6 are definitions chosen for this project, not market facts. Change them here and in the tests together.

## 1. Summary

1. **The app compiles and runs, but only part of the framework is in it.** Seven of 16 engines/modules do not compile and are not used by the app: Data, Context, Zone, Volume, Order Flow, Feature and Decision.
2. **The Structure engine is not reliable yet.** It repeats the same break on every tick, cannot return to a bearish trend while running live, and confirms swings one candle early.
3. **FVG and Order Block detection cannot fire in the app**, because inputs they need are never filled in.
4. **There is no working test safety net.** 18 of 23 test files do not compile, and nothing in the repo runs any of them. *(Fixed 2026-12-30, see "Old phase tests".)*
5. **No engine is quantitatively validated.** Phase documents marked "COMPLETED & VERIFIED" should not be read that way.
6. **The read-only rule holds.** No order, position or trade API is used anywhere in `Apps/` or `Include/`.

### How each claim was checked

| Label | Meaning |
|---|---|
| **Compiled** | MetaEditor build 6380, on a scratch copy of this commit |
| **Code** | Follows directly from reading the source |
| **Model** | Python port of the Structure logic on synthetic prices. It shows the logic's behaviour; it is not an MT5 run and not an accuracy figure |
| **Owner** | Reported by the owner from MT5, not re-run here |

Not done in this audit: running the app in MT5, Strategy Tester runs, or any test on real XAUUSD history. The terminal's current log contains no Sentinel lines.

## 2. Status matrix

Each column is a separate claim. "Visually validated" and "quantitatively validated" are **No** for every row.

| Module | Implemented | Compiles | Initialized in app | Processes data in app | Meaningful output |
|---|---|---|---|---|---|
| Data Engine | Yes | **No** (3 errors) | No | No, app builds its own partial snapshot | No |
| Context Engine | Yes | **No** (7) | No | No, app fills `SMarketContext` by hand | No |
| Structure | Partial | Yes | Yes | Yes | **Partly**: swings mostly, trend/BOS/CHOCH no |
| Liquidity | Partial | Yes | Yes | Yes | No: duplicated pools and sweeps |
| Zones | Partial | **No** (20) | No | No | No |
| Session | Yes | Yes | Yes | Yes | Partly: session name only, offset unverified |
| Market State | Partial | Yes | Yes | Yes | Weak: depends on missing inputs |
| Volume | Partial | **No** (7) | No | No | No |
| Order Flow | Placeholder | **No** (7) | No | No | No |
| Features | Partial | **No** (7) | No | No | No |
| Decision | Placeholder | **No** (7) | No | No, app copies the confluence score | No |
| Order Block | Placeholder | Yes | Yes | Called, can never detect | No |
| FVG | Yes | Yes | Yes | Called, can never detect | No |
| Confluence | Yes | Yes | Yes | Yes | No: biased and mostly missing inputs |
| Visualization | Partial | Yes | Yes | Yes | Structure layer only |
| ICT validation | Yes | Yes | Object exists | **Never called** | No |

App build: **0 errors, 1 warning** (`no indicator plot defined for indicator`). The warning is harmless for an object-drawing indicator; `#property indicator_plots 0` states the intent.

The deployed MT5 copy (terminal `056E42FA...`, `MetaTrader 5_4`) matches the repo: 271 files compared, no differences apart from line endings.

## 3. Actual runtime pipeline

```
OnCalculate -> ProcessTickCycle   (SentinelAppEngine.mqh:105)
  1 hand-built market snapshot    bid, ask, spread, time, current candle only
  2 Structure                     reads candles itself through iHigh/iLow/iTime
  3 Liquidity -> 4 Session -> 5 Market State
  6 Order Block -> 7 FVG          run, but starved of inputs
  8 Confluence
  9 "Decision" = copy of the confluence score
 10 Render
Not in the pipeline: Data, Context, Zones, Volume, Order Flow, Features, Decision, ICT, EventBus, SnapshotHistory
```

| Missing input | Consequence |
|---|---|
| `previousCandle` never set | FVG engine never sees a closed bar |
| Volume engine absent, state stays `NORMAL` | Order Block detector requires `SPIKE`, so it never fires |
| `point` never set | Equal-high/low bounds have zero width; FVG falls back to 0.00001 |
| `structure.trendStrength` never calculated | Market State can never report a `TRENDING` state |
| Config and EventBus passed as `NULL` | Settings cannot be changed; no events are published |

## 4. Structure engine and Sprint 1

### What the Sprint 1 panel actually showed

| Panel value | Real meaning |
|---|---|
| Swings Detected: **20** | The display buffer limit (`MathMin(..., 20)`), not a count |
| BOS Breaks: **10** | The display buffer limit (`MathMin(..., 10)`). Likely one break repeated |
| Quality: **100.0%** | BOS count / swing count, capped at 100. Repeats inflate it, and it starts at 100. **It does not measure accuracy** |

### Defects

| ID | Severity | Defect | Location | Evidence |
|---|---|---|---|---|
| S1 | Critical | **A break is recorded again on every tick** while price stays beyond the swing. `isBroken` is never set to true. CHOCH has the same fault | `StructureEngine.mqh:105-129` | Code; Model: uptrend 66,753 BOS records for 386 distinct swings |
| S2 | Critical | **Live trend cannot turn bearish.** After the first live major high, only higher highs can become major, because the distance test compares bar offsets that are always 5 when live | `SwingClassifier.mqh:27` | Code; Model: 20 simulated downtrends, never bearish after 300 live bars |
| S3 | High | **Lows are classified against the last major high**, so almost every low is "major" | `StructureEngine.mqh:144` | Code; Model: 1,066 of 1,066 lows in downtrend runs |
| S4 | High | **Swings confirm one candle early.** The fifth right-hand candle is the one still forming, and a swing is never withdrawn. A reload can show different swings | `StructureEngine.mqh:192, 204, 220` | Code; Model: 417 of 4,417 live swings (9.4%) later invalidated |
| S5 | High | **Breaks use the live price, not a candle close**, so a brief spike counts as BOS | `BOSDetector.mqh:26`, fed bar 0 | Code |
| S6 | High | **No historical BOS/CHOCH.** The history scan only finds swings | `StructureEngine.mqh:189-199` | Code |
| S7 | High | A CHOCH does not change the trend | `StructureEngine.mqh:119-129` | Code |
| S8 | Medium | Bullish is reported with one high and one low, because missing previous swings count as price 0 | `TrendAnalyzer.mqh:18-23` | Code |
| S9 | Medium | Internal trend is never updated, so `PULLBACK` is unreachable. `DISTRIBUTION` is never assigned | `StructureEngine.mqh:134`, `MarketStateMachine.mqh` | Code |
| S10 | Medium | If several bars arrive at once after a disconnect, only one is checked for a swing | `StructureEngine.mqh:201-206` | Code |
| S11 | Medium | Re-initializing does not clear swings, breaks or statistics | `StructureEngine.mqh:59-80` | Code |

**Sound:** the pivot comparison itself, history scan direction, and swing time/price placement. In the model no valid swing was missed.

**Look-ahead:** none found in the live path. S4 is the opposite problem: confirming too early.

## 5. Other engines

### Liquidity
- The same pools are added on every tick, so the 500-slot buffer fills with duplicates. `activePoolsCount` is meaningless (`LiquidityEngine.mqh`, steps 1-3).
- Pools are never marked swept or consumed. One sweep repeats every tick, and the last sweep direction never expires.
- Only the newest pool is tested for sweeps. Sell-side is added after buy-side, so ordinary buy-side sweeps are normally never tested.
- Partial and complete sweeps are not implemented. Confidence (85/90) and volume (500/1000) are fixed numbers.

### Order Blocks
- No origin candle or displacement logic. The zone is the latest swing price plus or minus `spread * 5`, where spread is in **points** but used as **price**.
- With volume connected, one BOS would create a new block every tick until the 100-slot store is full. It never frees space.
- Mitigation and invalidation are treated as the same thing.

### FVG
- The three-candle rule is correct. It needs its input, a history back-fill, and a store that does not stop at 100 gaps.
- Touches count ticks, not visits.

### Session and Market State
- Session hours assume broker time is GMT+2, with no daylight saving. **Check this against your Exness server time.**
- Previous day/week/month levels come only from ticks seen since loading. Until the first rollover they are placeholders (0 and 999999).
- "Volatility" is derived from spread, not price movement. Confidence is fixed at 85.

### Volume and Order Flow
- Volume reads per-tick volume, usually zero for CFDs, instead of candle tick volume. POC, VAH and VAL are not implemented despite `CHAT_HISTORY.md`.
- Order Flow "buying pressure" is only trend times a constant (60/40/50), raised on volume spikes. It adds no independent information.

### Confluence, Decision and ICT
- **Bullish bias:** London/New York sessions and high volume always count as bullish, never bearish.
- The London/New York overlap counts as neutral and as "outside killzone".
- Order Flow repeats the Structure trend, so one signal would be counted twice.
- Confidence values are fixed constants. Two different classes are both named `CConfluenceEngine`, so Decision and Confluence cannot be compiled together.
- The ICT "Market Structure Shift" check passes for any trend, with no shift needed.

## 6. Application and visualization

| ID | Severity | Finding | Location |
|---|---|---|---|
| V1 | High | **Turning a layer off does not remove its drawings.** The pool is cleared in memory but chart objects stay | `RenderingManager.mqh:47`, `ObjectPoolRenderer.mqh:40` |
| V2 | High | **Order Block, FVG and session drawings are placeholders** placed at the current price or a fixed time offset, not at detected positions | `OverlayManager.mqh:131-158` |
| V3 | Medium | Startup log is not evidence: "[OK]" and timings are hardcoded and results of `Initialize` are ignored | `SentinelAppEngine.mqh:65-91` |
| V4 | Medium | Candle inspection stores the clicked bar but shows nothing; snapshot history is not connected | `VisualizationEvents.mqh` |
| V5 | Medium | Replay controller is a stub; pause and speed do nothing | `SentinelAppReplayController.mqh` |
| V6 | Low | FPS starts at a hardcoded 60, memory at 32 KB, and per-engine timings are never measured | `SentinelAppPerformanceTracker.mqh` |

Confirmed by reading: it is an indicator, it processes on each `OnCalculate`, and shutdown removes objects with the `SENTINEL_VIS_` prefix. The text panel (`Comment`) is not cleared on removal.

## 7. Compilation and tests

**Why seven modules fail:** MQL5 does not allow pointers to structs (`const SSnapshot* GetSnapshot()`) or inheriting from two classes. Structure, Liquidity, Session and State were already converted to the working pattern; these seven were not. Some also use names that do not exist (`time_msc` on the snapshot, `ENUM_EVENT_TYPE`).

| Test result | Files |
|---|---|
| Compile (5) | Phase15Confluence, Phase15Demo, Phase16Demo, Phase17Demo, Phase17ICTValidation |
| Do not compile (18) | Foundation, GoldenPipeline, Phase 2-14 demos, Phase16Visualization, both Phase 18 tests |

- No test file has an `OnStart` or other entry point, so none can run as delivered.
- Existing tests mainly feed in ready-made values and check they come back. None checks swings, BOS or CHOCH against known candles.
- `CEventQueue`/`CEventBus.ProcessQueue` delivers only the newest queued event and discards the rest. Not currently used.

## 8. Technical risks

1. **False confidence** from 100% quality, fixed confidence scores and "[OK]" logs. Highest risk.
2. **Error propagation:** every later engine depends on Structure, so validating them first would be wasted work.
3. **Repainting:** S4 and S6 make live results differ from results after a reload, which would invalidate any backtest.
4. **Instrument assumptions:** tolerances are in fixed points and depend on the broker's digit count for gold.

## 9. Recommended next task

**Structure correctness, preceded by a small input fix.** The pipeline gap is real, but Structure reads candles directly and is not blocked by it. Repairing the seven modules first would only connect more engines to a wrong trend.

| Step | Work | Files |
|---|---|---|
| 1 | Fill the market snapshot: symbol, timeframe, point, digits, previous candle, tick volume | `Apps/SentinelDeveloper/SentinelAppEngine.mqh` |
| 2 | Fix S1-S11: closed candles only, one event per swing, history replayed bar by bar through the same code as live | `StructureEngine.mqh`, `SwingClassifier.mqh`, `TrendAnalyzer.mqh`, `BOSDetector.mqh`, `CHOCHDetector.mqh`, `StructureStatistics.mqh`, `StructureCache.mqh`, `StructureSnapshot.mqh` |
| 3 | Replace the quality percentage with true counts; make layer toggles remove drawings | `SentinelAppMenu.mqh`, `ObjectPoolRenderer.mqh`, `RenderingManager.mqh` |
| 4 | Add a runnable test script with hand-worked expected results | new `Include/SENTINEL/Tests/StructureValidationTest.mqh`, new `Apps/SentinelTests/SentinelStructureTests.mq5` |

**Then:** repair the seven non-compiling modules, followed by Liquidity, Order Blocks, FVG and the rest in roadmap order.

### Testing
1. Compile the app and test script.
2. Seven fixed candle scenarios: bullish trend, bearish trend, range, bullish reversal, bearish reversal, false breakout, multiple swings.
3. **Live-versus-reload test:** feeding candles one at a time must give the same events as loading them all at once.
4. Strategy Tester visual run on XAUUSD M5 and H1.
5. Hand-labelled historical sample for precision and recall.

### Done when
- Every scenario gives exactly the expected events, and each swing breaks at most once.
- A downtrend is reported as bearish.
- Live and reload results are identical.

This would prove the rules are implemented correctly. It would not show that BOS or CHOCH predict price; that needs the later research stage.
