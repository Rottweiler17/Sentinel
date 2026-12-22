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

**Still open:** the seven non-compiling modules, the 18 non-compiling test files, V2-V6, `trendStrength`, and everything in section 5. FVG detection now receives candles in the app, but its results are unvalidated and its drawing is still a placeholder.

**Not yet done for Structure:** real XAUUSD data, Strategy Tester, and precision/recall against hand-labelled swings.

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
4. **There is no working test safety net.** 18 of 23 test files do not compile, and nothing in the repo runs any of them.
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
