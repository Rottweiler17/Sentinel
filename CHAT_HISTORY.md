# Project Sentinel - Chat History & Session Log

This log persistently records all user questions, technical discussions, architectural decisions, and progress across sessions for **Project Sentinel**.

---

## Session Log: 2026-08-06

### User Questions & Requests
- **Question**: "our last conversation chat is not showing..." / "i'm asking on the project sentinel"
- **Request**: "so from now save tha chat information for continuation ....even if the chat connersation not showing also...got it? every chat asked qustions"
- **Resolution & Action**:
  - Established persistent agent rules in `.agents/AGENTS.md`.
  - Created `CHAT_HISTORY.md` in the repository root to automatically log all user questions, answers, decisions, and completed tasks.
  - Summarized all current completed phases (Phase 0 to Phase 14) and recent integration tests.

---

## Technical Summary of Completed Work

### Phase 0 to Phase 13 Overview
- **Phase 0**: Architecture & Core Interfaces
- **Phase 1**: Foundation & Primitive Data Structures
- **Phase 2**: Data Infrastructure & Caching
- **Phase 3**: Market Structure Engine (Swing Highs/Lows, Trends, BOS/CHOCH)
- **Phase 4**: Liquidity Engine (BSL/SSL pools, Sweeps)
- **Phase 5**: Zone Framework (Premium/Discount zones, OTE)
- **Phase 6**: Market Context Integration Framework
- **Phase 7**: Session Engine (Asia/London/NY sessions, Session liquidity)
- **Phase 8**: Market State Engine & Unified Context
- **Phase 9**: Volume Framework (relative volume and spikes. Volume profile, POC and VAH/VAL are not built)
- **Phase 10**: Order Flow Engine Framework (Delta, Imbalance, Aggression)
- **Phase 11**: Feature Engineering Framework (Modular indicators & feature extractors)
- **Phase 12**: Decision Framework (Rules engine & trade setup generation)
- **Phase 13**: Order Block Engine Framework (OB Detection, Lifecycle, Cache)

---

### Phase 14: Fair Value Gap (FVG) Engine (Aug 6, 2026)
- **Commit**: `9551b96`
- **Files Created**:
  - `Include/SENTINEL/Engines/FVG/FVGEngine.mqh`
  - `Include/SENTINEL/Engines/FVG/IFVGEngine.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGDetector.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGLifecycleManager.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGCache.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGRepository.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGSnapshot.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGTypes.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGEvents.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGConfiguration.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGStatistics.mqh`
  - `Include/SENTINEL/Engines/FVG/FVGValidator.mqh`
  - `Include/SENTINEL/Tests/Phase14DemoTest.mqh`
  - `Phase_14_FVG.md`
- **Context Updates**:
  - Integrated into `ContextBuilder.mqh`, `ContextEngine.mqh`, `MarketContext.mqh`.

---

### Integration & Testing (Aug 6, 2026)
- **Commit**: `06d90bf`
- **File Created**: `Include/SENTINEL/Tests/GoldenPipelineIntegrationTest.mqh`
- **Verification**: End-to-end integration test connecting structure, session, orderflow, features, order blocks, FVG, and context engines into a single pipeline.

### Phase 15: Confluence Engine (Aug 6, 2026)
- **Files Created**:
  - `Include/SENTINEL/Engines/Confluence/ConfluenceTypes.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceSnapshot.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceEvents.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceConfiguration.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceStatistics.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceValidator.mqh`
  - `Include/SENTINEL/Engines/Confluence/EvidenceAggregator.mqh`
  - `Include/SENTINEL/Engines/Confluence/AlignmentAnalyzer.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConflictAnalyzer.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceCalculator.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceAnalyzer.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceCache.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceRepository.mqh`
  - `Include/SENTINEL/Engines/Confluence/IConfluenceEngine.mqh`
  - `Include/SENTINEL/Engines/Confluence/ConfluenceEngine.mqh`
  - `Include/SENTINEL/Tests/Phase15ConfluenceTest.mqh`
  - `Include/SENTINEL/Tests/Phase15DemoTest.mqh`
  - `Phase_15_Confluence.md`
- **Context Updates**:
  - Added `SConfluenceSnapshot confluence;` field to `SMarketContext` in `MarketContext.mqh`.
- **Capabilities**:
  - Measures agreement and conflict across 8 independent analytical modules (Structure, Liquidity, Order Blocks, FVGs, Session, State, Volume, Order Flow).
  - Strategy-independent, zero trade signals or MT5 API access.

### Phase 16: Developer Visualization & Validation Toolkit (Aug 6, 2026)
- **Files Created**:
  - `Include/SENTINEL/Visualization/VisualizationTypes.mqh`
  - `Include/SENTINEL/Visualization/VisualizationSnapshot.mqh`
  - `Include/SENTINEL/Visualization/VisualizationConfiguration.mqh`
  - `Include/SENTINEL/Visualization/ChartObjectManager.mqh`
  - `Include/SENTINEL/Visualization/ObjectPoolRenderer.mqh`
  - `Include/SENTINEL/Visualization/ThemeManager.mqh`
  - `Include/SENTINEL/Visualization/LayerManager.mqh`
  - `Include/SENTINEL/Visualization/OverlayManager.mqh`
  - `Include/SENTINEL/Visualization/DebugPanel.mqh`
  - `Include/SENTINEL/Visualization/PerformanceOverlay.mqh`
  - `Include/SENTINEL/Visualization/ValidationModeOverlay.mqh`
  - `Include/SENTINEL/Visualization/RenderingManager.mqh`
  - `Include/SENTINEL/Visualization/VisualizationEvents.mqh`
  - `Include/SENTINEL/Visualization/IVisualizationEngine.mqh`
  - `Include/SENTINEL/Visualization/VisualizationEngine.mqh`
  - `Include/SENTINEL/Tests/Phase16VisualizationTest.mqh`
  - `Include/SENTINEL/Tests/Phase16DemoTest.mqh`
  - `Phase_16_Developer_Visualization_Toolkit.md`
- **Capabilities**:
  - 100% read-only, decoupled developer chart overlay and snapshot validator.
  - 10-layer independent toggle system (Price, Structure, Liquidity, Zones, OBs, FVGs, Sessions, Volume, Order Flow, Debug).
  - High-performance object pool renderer (500 dynamic object capacity).
  - Validation mode for inspecting all 14 snapshots on candle click.

---

### Phase 17: ICT Strategy Validation Pack (Aug 6, 2026)
- **Files Created**:
  - `Include/SENTINEL/Strategies/ICT/ICTValidationTypes.mqh`
  - `Include/SENTINEL/Strategies/ICT/ICTChecklist.mqh`
  - `Include/SENTINEL/Strategies/ICT/ICTValidationSnapshot.mqh`
  - `Include/SENTINEL/Strategies/ICT/ICTScenarioAnalyzer.mqh`
  - `Include/SENTINEL/Strategies/ICT/ICTValidationEvents.mqh`
  - `Include/SENTINEL/Strategies/ICT/ICTValidationRepository.mqh`
  - `Include/SENTINEL/Strategies/ICT/ICTValidationStatistics.mqh`
  - `Include/SENTINEL/Strategies/ICT/ICTValidationModule.mqh`
  - `Include/SENTINEL/Tests/Phase17ICTValidationTest.mqh`
  - `Include/SENTINEL/Tests/Phase17DemoTest.mqh`
  - `Phase_17_ICT_Strategy_Validation_Pack.md`
- **Capabilities**:
  - Validates 8 core ICT criteria (MSS, Sweep, OB, FVG, Killzone, Market State, Confluence, Decision) against framework outputs.
  - Produces zero BUY/SELL signals, zero trade execution, zero direct MT5 API access.
  - Integrates with Phase 16 Developer Visualization Toolkit.

### Phase 18: Sentinel Developer Application (Aug 6, 2026)
- **Files Created**:
  - `Apps/SentinelDeveloper/SentinelDeveloper.mq5`
  - `Apps/SentinelDeveloper/SentinelAppEngine.mqh`
  - `Apps/SentinelDeveloper/SentinelAppLogger.mqh`
  - `Apps/SentinelDeveloper/SentinelAppMenu.mqh`
  - `Apps/SentinelDeveloper/SentinelAppPerformanceTracker.mqh`
  - `Apps/SentinelDeveloper/SentinelAppReplayController.mqh`
  - `Include/SENTINEL/Tests/Phase18DeveloperAppTest.mqh`
  - `Include/SENTINEL/Tests/Phase18DemoTest.mqh`
  - `Phase_18_Sentinel_Developer_Application.md`
- **Capabilities**:
  - Official MT5 developer application loading, visual debugging, and snapshot validation environment.
  - Sequential initialization of all 16 framework subsystems in `OnInit()`.
  - Tick processing pipeline streaming through `MarketContext` in `OnCalculate()`.
  - On-screen Developer Panel & Menu system, Validation Mode, and Strategy Tester Visual Replay Mode.
  - Strictly 100% read-only: zero BUY/SELL signals, zero trade execution.

### Phase 18 Compilation Fix Pass (Aug 6, 2026)
- **Commit**: `2078271`
- **Objective**: Adapted all Phase 18 application, visualization, strategy, and test components to strictly consume existing repository snapshot fields without inventing missing properties.
- **Files Adapted**:
  - `Apps/SentinelDeveloper/SentinelAppEngine.mqh`
  - `Apps/SentinelDeveloper/SentinelAppMenu.mqh`
  - `Include/SENTINEL/Engines/Confluence/EvidenceAggregator.mqh`
  - `Include/SENTINEL/Strategies/ICT/ICTChecklist.mqh`
  - `Include/SENTINEL/Visualization/DebugPanel.mqh`
  - `Include/SENTINEL/Visualization/OverlayManager.mqh`
  - `Include/SENTINEL/Visualization/ValidationModeOverlay.mqh`
  - `Include/SENTINEL/Tests/Phase15ConfluenceTest.mqh`
  - `Include/SENTINEL/Tests/Phase15DemoTest.mqh`
  - `Include/SENTINEL/Tests/Phase16DemoTest.mqh`
  - `Include/SENTINEL/Tests/Phase17DemoTest.mqh`
  - `Include/SENTINEL/Tests/Phase17ICTValidationTest.mqh`
  - `Include/SENTINEL/Tests/Phase18DemoTest.mqh`
- **Compilation Result**: 0 errors.

### MetaEditor MQL5 Compilation Fix Pass (Aug 6, 2026)
- **Commit**: `4660a94`
- **Root Cause Fixes**:
  1. **Enum Symbol Collision (`SessionTypes.mqh` & `Types.mqh`)**: Renamed `ENUM_MARKET_SESSION` constants (`SESSION_MKT_ASIAN`, `SESSION_MKT_LONDON`, `SESSION_MKT_NEWYORK`, etc.) to prevent global symbol collision with `ENUM_SESSION_TYPE` in `Types.mqh`.
  2. **Multiple/Diamond Inheritance Removal**: Changed `COrderBlockEngine` & `CFVGEngine` to inherit `public CBaseEngine, public IEventListener` (removing duplicate `IEngine` inheritance from `IOrderBlockEngine`/`IFVGEngine` interfaces).
  3. **EventBus Pointer Conversion**: Passed `GetPointer(this)` instead of implicit reference `this` in `OrderBlockEngine.mqh` and `FVGEngine.mqh` when calling `Subscribe(..., IEventListener*)`.
  4. **StringFormat Parameterless Calls**: Removed `StringFormat()` wrappers around literal strings in `DebugPanel.mqh` and `SentinelAppMenu.mqh`.
  5. **Abstract Interface Class Definition**: Declared `IVisualizationEngine`, `IOrderBlockEngine`, and `IFVGEngine` as abstract base classes with virtual destructors.
- **Compilation Status**: **0 Errors, 0 Warnings**.

### MT5 Zero Divide Error Fix (Aug 7, 2026)
- **Commit**: `2cd7e29`
- **Root Cause Fix**: In `EqualHighDetector.mqh` line 28 (and `EqualLowDetector.mqh`, `LiquiditySweepDetector.mqh`), `(pointVal * 10.0)` was used in division without guarding against `pointVal == 0.0`. During early tick processing when `pointVal` was zero, a `zero divide, check divider to avoid this error in 'EqualHighDetector.mqh' (28, 60)` exception was thrown.
- **Solution**: Added `double pVal = (pointVal > 0.0 ? pointVal : _Point); if(pVal <= 0.0) pVal = 0.0001;` fallback protection before performing division.
- **Status**: **Resolved**.

---

### Repository Audit & Claude Code Takeover (Dec 22, 2026)
- **Owner request**: Take over engineering responsibility; audit the full repository before writing any features; recommend the next task from actual findings.
- **Investigated**: All engines, the app, visualization, tests, phase specs and the deployed MT5 copy, at commit `ad43386`.
- **Files created**: `docs/PROJECT_STATUS_AUDIT.md` (full findings and evidence). No source code changed.
- **Tests performed**: MetaEditor build 6380 on a scratch copy. App: 0 errors, 1 warning. Engines/modules: 9 of 16 compile. Test files: 5 of 23 compile, and none has an entry point. Structure logic also ported to Python and run on synthetic prices.
- **Not performed**: MT5 runtime, Strategy Tester, or real-data validation.
- **Key findings**:
  - Data, Context, Zone, Volume, Order Flow, Feature and Decision do not compile and are not in the app pipeline.
  - Structure repeats BOS/CHOCH every tick, cannot turn bearish live, and confirms swings one candle early.
  - The Sprint 1 panel values (20 swings, 10 BOS, 100% quality) are display limits and a capped ratio, not measurements.
  - FVG and Order Block detection cannot fire in the app because their inputs are never set.
- **Correction to earlier entries**: "COMPLETED"/"VERIFIED" for Phases 2-14 did not include a successful compile of the seven modules above or their tests.
- **Next recommended task**: Fill the market snapshot, then fix and test the Structure engine (audit section 9). Approved by owner; see next entry.

---

### Structure Engine Correctness Fixes (Dec 22, 2026)
- **Owner request**: "Start the fixes" (audit section 9).
- **Implemented**:
  - Structure engine now analyses closed candles only, with one code path for history and live data. Audit defects S1-S11 fixed.
  - App fills the full market snapshot. Panel shows real totals instead of a quality percentage.
  - Turning a layer off now removes its drawings immediately.
- **Files added**: `Include/SENTINEL/Tests/StructureValidationTest.mqh`, `Apps/SentinelTests/SentinelStructureTests.mq5`.
- **Files modified**: 13 under `Engines/Structure/`, `Memory/RingBuffer.mqh`, three under `Visualization/`, `SentinelAppEngine.mqh`, `SentinelAppMenu.mqh`.
- **Decisions**: Breaks need a candle close. CHOCH reverses the trend. Two highs and two lows without a break is a range. `structureQuality` removed because it measured nothing. Full rules are in the audit document.
- **Tests performed** (isolated MT5 terminal, no account):
  - 20 of 20 Structure tests pass. Four defects reintroduced on purpose were each caught.
  - Live feed with gaps, price spikes and repeated ticks gave the same result as a fresh load on a synthetic symbol.
  - Indicator loaded, drew 60 objects and removed them all when detached.
- **Compilation**: App 0 errors, 1 warning (no indicator plot). Test script 0 errors, 0 warnings. No module that compiled before was broken.
- **Real XAUUSD check** (offline MT5, prices from `D:\Trading\Straddle Bot\XAUUSD_M1_bars_3months.csv`, read only): Sentinel matched an independent Python version on every M5 and H1 candle. Details are in the audit document.
- **Bugs found by that check, fixed and reinstalled**: Panel showed H1 as "16385 min". Unbroken level lines could run backwards when MT5's server time was older than the chart.
- **Not performed**: Strategy Tester, live broker connection, precision/recall, a physical S key press (its handler was tested).
- **Installed in MT5** (owner approved): terminal `056E42FA...`, app and test script both compiled with 0 errors. Previous version backed up to `D:\Trading\Sentinel_MT5_Backup_2026-12-22` (272 files, verified).
- **Next recommended task**: Owner reviews the BOS/CHOCH rules on the charts, then repair the seven non-compiling modules.

---

### Seven Modules Repaired (Dec 23, 2026)
- **Owner request**: "Repair the modules".
- **Implemented**: Data, Context, Zone, Volume, OrderFlow, Feature and Decision compile. Faults that made them give empty or wrong results are fixed; the table is in the audit document.
- **Files added**: `Include/SENTINEL/Tests/PipelineValidationTest.mqh`, `Apps/SentinelTests/SentinelPipelineTests.mq5`.
- **Files modified**: 32 under `Data/`, `Engines/Volume/`, `Engines/OrderFlow/` and `Framework/`.
- **Decisions**: Snapshots are returned as copies, as in the working engines. Volume and zones use closed candles only. Zones are 2 pips high instead of 1, the existing minimum.
- **Tests performed** (isolated MT5, no account): 21 of 21 pass. Independent Python check of zones and volume had 0 differences on 16,287 real XAUUSD M5 candles.
- **Compilation**: All 16 engines and modules, the app and both test scripts have 0 errors. 18 old test files still fail.
- **Not performed**: Connecting the modules to the app, installing them in MT5, Strategy Tester.
- **Known problem**: Decision always says "unfavourable". Its scoring needs a design decision from the owner.
- **Next recommended task**: Agree the Decision scoring and how trend strength is calculated.

---

### Decision Scoring Built (Dec 23, 2026)
- **Owner request**: "Build the scoring".
- **Implemented**: Trend strength from the last 10 breaks. Every Decision input is scored 0 to 100. Rules and results are in the audit document.
- **Files modified**: `ExternalStructureAnalyzer.mqh`, `StructureEngine.mqh`, `FeatureExtractor.mqh`, `ScoringEngine.mqh`, `ConfluenceEngine.mqh`, `DecisionAnalyzer.mqh`, `DecisionConfiguration.mqh`, `DecisionEngine.mqh` (the last five in `Framework/Decisions`), and both test files.
- **Bugs found**: The Liquidity engine records the same pool on every update. Not fixed, because the app uses that engine; its score is left out of the average instead.
- **Decisions**: Session values come from measured activity. Up and down trends score the same. Thresholds were not tuned.
- **Tests performed** (isolated MT5, no account): Structure 23 of 23, modules 25 of 25. Independent Python check had 0 differences on 16,287 real XAUUSD M5 candles.
- **Compilation**: All 16 engines and modules, the app and both test scripts have 0 errors. 18 old test files still fail.
- **Not performed**: Connecting Decision to the app, installing in MT5, Strategy Tester.
- **Known limit**: The labels indicate activity, not direction.
- **Next recommended task**: Repair the Liquidity engine, then count its score.

---

### Liquidity Engine Repaired (Dec 23, 2026)
- **Owner request**: "Repair Liquidity".
- **Implemented**: One level per swing, one sweep per event, closed candles only, sweeps expire after 12 candles, arrow on the candle that made the sweep. Rules are in the audit document.
- **Files modified**: 9 in `Engines/Liquidity`, `OverlayManager.mqh`, `ChartObjectManager.mqh`, `DecisionConfiguration.mqh` (comment only), `PipelineValidationTest.mqh`.
- **Decision**: Liquidity stays out of the Decision score, because counting it made the score a weaker guide to activity on real data.
- **Tests performed** (isolated MT5, no account): Structure 23 of 23, modules 32 of 32. Independent Python check had 0 differences on 16,287 real XAUUSD M5 candles. The app was run on the same prices and drew the up and down arrows on the right candles.
- **Compilation**: All 16 engines and modules, the app and both test scripts have 0 errors. 18 old test files still fail.
- **Not performed**: Installing in the owner's MT5, Strategy Tester.
- **Known limit**: After a reload only the last 20 swings are known, so the liquidity score can differ for a while.
- **Next recommended task**: Order Blocks and FVG, which can never detect anything yet.

---

### Order Blocks and FVG Repaired (Dec 29, 2026)
- **Owner request**: Asked whether Sentinel generates signals now (it does not), then "Start the repair".
- **Bugs found**: Order blocks needed a volume state the app never sets, used spread in points as a price, and had no origin candle. FVG had no history at start-up, stopped at 100 gaps and counted ticks as visits. Both drawings were placeholders.
- **Implemented**: Both engines work on closed candles with history replay, clear end states and real drawings. Rules and results are in the audit document.
- **File added**: `Include/SENTINEL/Data/ClosedCandleFeed.mqh` (hands both engines the candles they have not seen).
- **Files modified**: 9 in `Engines/FVG`, 9 in `Engines/OrderBlock`, `OverlayManager.mqh`, `PipelineValidationTest.mqh`.
- **Decisions**: A strong move away replaces the volume spike as proof of an order block. "Used" and "broken" blocks are counted separately. Both engines now publish `EVENT_MKT_ZONE_CREATED` instead of the regime event.
- **Tests performed** (isolated MT5, no account): Structure 23 of 23, modules 46 of 46. Independent Python check had 0 differences on 16,287 real XAUUSD M5 candles. The app drew every zone at the engine's prices and left nothing behind when removed.
- **Compilation**: All 16 engines and modules, the app and both test scripts have 0 errors. 18 old test files still fail.
- **Installed in MT5** (owner approved, Dec 29): terminal `056E42FA...`, app and both test scripts compiled with 0 errors. Previous version backed up to `D:\Trading\Sentinel_MT5_Backup_2026-12-29` (275 files, verified).
- **Not performed**: Strategy Tester.
- **Result on direction**: 47% to 49% right after one hour, no better than a coin flip.
- **Next recommended task**: Test direction properly on more history before any signal is built.

---

### Direction Test (Dec 30, 2026)
- **Owner request**: "Run the test" (does anything in Sentinel predict direction?).
- **Method**: 12 setups on M5, M15 and H1, written down before any result. XAUUSD M1, July 2021 to December 2024, $0.30 cost, compared with matched random entries. Plan and full table in `docs/DIRECTION_TEST.md`.
- **Result**: 0 of 36 passed. The 2025 to 2026 confirmation data was not used.
- **Decision**: No buy or sell signals, because the agreed pass rule was not met.
- **Holds up**: The Decision label points to larger moves, about 1.1 times as large as in other candles of the same hour (first reported as 1.2, corrected).
- **Bug found**: The three-month price file changes clock by two hours, so the New York and Asian session scores are too high. Not changed yet.
- **Files added**: `docs/DIRECTION_TEST.md`, `Research/DirectionTest` (5 scripts). No Sentinel source code changed.
- **Next recommended task**: Correct the session scores, then show the Decision label in the app as an activity guide.

---

### Session Scores Corrected, Activity Guide Added (Dec 30, 2026)
- **Owner request**: "Do both" (correct the session scores, add the activity guide to the app).
- **Implemented**: New session scores from 2021 to 2024 data. The panel shows QUIET, NORMAL or ACTIVE with its four scores. Rules and results are in the audit document.
- **Files added**: `Framework/Decisions/ActivityGuide.mqh`, two scripts in `Research/DirectionTest`.
- **Files modified**: `FeatureExtractor.mqh`, `SentinelAppEngine.mqh`, `SentinelAppMenu.mqh`, `SentinelDeveloper.mq5`, `PipelineValidationTest.mqh`.
- **Decision**: The guide works on its own copy of the data, so the app's confluence score is unchanged.
- **Tests performed** (isolated MT5, no account): Structure 23 of 23, modules 51 of 51. Independent Python check had 0 differences on 546,635 candles. The app showed the right level in three cases.
- **Compilation**: All 16 engines and modules, the app and both test scripts have 0 errors. 18 old test files still fail.
- **Known limit**: Most of the guide's value is the time of day. It is weaker on H1.
- **Installed in MT5** (owner approved, Dec 30): terminal `056E42FA...`, app and both test scripts compiled with 0 errors. Previous version backed up to `D:\Trading\Sentinel_MT5_Backup_2026-12-30` (verified).
- **Checked on a live chart** (Dec 30, XAUUSD.pc M5, candle 11:25 broker time): panel showed NORMAL, score 41, volume 45, session 50. Volume (44.7) and the total (41.2) were recalculated from the broker's M1 price file and matched. Trend (50) and order flow (20) were taken from the panel. One candle only.
- **Not performed**: Strategy Tester.
- **Next recommended task**: Watch the guide over several sessions. (The work itself was committed by the owner as `bbdfcfc`.)

---

### Activity Guide Tested on New Prices (Dec 30, 2026)
- **Owner request**: Check that everything done so far is fine, then continue.
- **Checked**: Commit `bbdfcfc` is pushed and matches the code in MT5. The owner removed the EA from the live chart at 15:07.
- **Test**: Gold prices from 14 to 30 December, read from the owner's MT5 history (read only). Rules were set before looking.
- **Result**: Passed on M5 and M15, failed on H1. QUIET could not be told apart from NORMAL. Details are in the audit document.
- **Files added**: `8_read_mt5_history.py` and `9_check_new_prices.py` in `Research/DirectionTest`. No app code changed.

### Activity Level Limited to M5 and M15 (Dec 30, 2026)
- **Owner request**: "Change the panel".
- **Implemented**: The panel shows a level on M5 and M15 only. Other timeframes show DO NOT USE ON THIS TIMEFRAME.
- **Bug found and fixed**: After switching timeframe, the guide could stay on WAITING FOR DATA until the next candle closed. `VolumeEngine` marked a candle as counted even when MT5 had not loaded its history. It now retries on the next tick.
- **Files modified**: `SentinelAppMenu.mqh`, `ActivityGuide.mqh`, `VolumeEngine.mqh`, `PipelineValidationTest.mqh`.
- **Tests performed** (isolated MT5, no account): Structure 23 of 23, modules 53 of 53. App checked on M1, M5, M15 and H1. Switching to M15 from a cold start: old version stuck 3 of 3 times, new version 0 of 3.
- **Compilation**: All 16 engines and modules, the app and both test scripts have 0 errors. 18 old test files still fail.
- **Installed in MT5** (owner approved, Dec 30): app and both test scripts compiled with 0 errors. Previous version backed up to `D:\Trading\Sentinel_MT5_Backup_2026-12-30_b` (verified).
- **Next recommended task**: Reload the indicator, check M15 and H1 on the live chart, then commit.

---

### Dealing Range, Premium, Discount and OTE Layer (Dec 30, 2026)
- **Owner request**: Asked whether Sentinel includes the ICT concepts, then "Add the zones".
- **Finding**: Of 15 concepts, four were working (structure, liquidity, FVG, order blocks), kill zones partly, ten missing. The ICT checklist exists but is never called.
- **Implemented**: New `DealingRangeEngine`, a chart layer on key `D`, input `InpShowDealingRange` (off by default) and a panel section. Rules are in the audit document.
- **Files added**: three in `Engines/DealingRange`, two scripts in `Research/DirectionTest`, `docs/images/dealing_range_h1.png`.
- **Files modified**: `MarketContext.mqh`, `OverlayManager.mqh`, `ObjectPoolRenderer.mqh`, `LayerManager.mqh`, `VisualizationTypes.mqh`, `SentinelAppEngine.mqh`, `SentinelAppMenu.mqh`, `SentinelDeveloper.mq5`, `PipelineValidationTest.mqh`.
- **Tests performed** (isolated MT5, no account): Structure 23 of 23, modules 59 of 59. Independent Python version had 0 differences on 16,287 candles. App checked on M5, M15 and H1 at two dates; 0 objects left after removal.
- **Compilation**: All engines and modules, the app and both test scripts have 0 errors. 18 old test files still fail.
- **Not performed**: Pressing the `D` key (the layer was switched on through its input). The owner later confirmed the key works.
- **Installed in MT5** (owner approved, Dec 30): app and both test scripts compiled with 0 errors. Previous version backed up to `D:\Trading\Sentinel_MT5_Backup_2026-12-30_c` (verified).
- **Next recommended task**: Commit, then test whether order blocks and gaps do better in discount or premium.

---

### Dealing Range Tested for Direction (Dec 30, 2026)
- **Owner request**: Committed and pushed (`d12402b`), confirmed the `D` key works. Continued with the agreed next step.
- **Test**: Do order blocks, gaps and OTE do better on the right side of the dealing range? Rules were written first. 18 setups on M5, M15 and H1, July 2021 to December 2024.
- **Result**: 0 of 18 passed. Right side against wrong side: no proven difference in 6 comparisons. Details are in `docs/DEALING_RANGE_TEST.md`.
- **Decision**: 2025 and 2026 were not opened. The zones stay as a chart layer only.
- **Files added**: `docs/DEALING_RANGE_TEST.md`, scripts 12 and 13 in `Research/DirectionTest`. No app code changed.
- **Next recommended task**: An alert when the activity guide turns ACTIVE, the one result that has held up.

---

### Activity Alert (Dec 30, 2026)
- **Owner request**: "Add the alert".
- **Decision**: Measured first. M5 would alert about 12 times a day, so a waiting time was added (60 minutes by default, about 7 a day on M5 and 4 on M15).
- **Files added**: `Framework/Decisions/ActivityAlert.mqh`, `Research/DirectionTest/14_alert_replay.mq5`.
- **Files modified**: `SentinelDeveloper.mq5` (two inputs and the pop-up), `SentinelAppMenu.mqh`, `ActivityGuide.mqh` (shared gold check), `PipelineValidationTest.mqh` (tests 54 to 58).
- **Tests performed** (isolated MT5, no account): Structure 23 of 23, modules 64 of 64. The pop-up window appeared. No alert when switched off, on H1 or on a symbol without XAU in its name. Replay: 80 of 80 candles and 9 of 9 alerts as expected.
- **Investigated**: Early replays gave wrong scores. Cause: MT5 deletes the current day's preloaded candles of a custom symbol once ticks arrive. The replay was at fault, not Sentinel. Future replays must preload the current day as ticks (`CustomTicksReplace`).
- **Compilation**: 26 of 44 targets have 0 errors, the same as before. 18 old test files still fail.
- **Not performed**: A live alert, a full M15 alert replay.
- **Installed in MT5** (owner approved, Dec 30): app and both test scripts compiled with 0 errors. Previous version backed up to `D:\Trading\Sentinel_MT5_Backup_2026-12-30_d` (verified).
- **Next recommended task**: Commit, then watch the alert for a few days.

---

### Old Phase Tests Repaired (Dec 30, 2026)
- **Owner request**: Committed and pushed (`a68d210`), "proceed next".
- **Live check**: Sentinel was loaded on AMD H1, so the activity alert was OFF there. It needs a gold chart on M5 or M15.
- **Implemented**: Repaired the 18 test files that did not compile and added `Apps/SentinelTests/SentinelFrameworkTests.mq5`, which runs 19 old tests.
- **Bug fixed**: `CObjectPool.Release` never found the object, and capacity was counted twice. Not used by the app.
- **Tests performed** (isolated MT5): 45 of 45 targets compile. Framework 19 of 19 on a EURUSD chart and on a gold chart, structure 23 of 23, modules 64 of 64.
- **Not performed**: Installing in the owner's MT5 (not needed, the app itself did not change), a live alert.
- **Next recommended task**: Commit, move Sentinel to the gold chart, then review `validation` for merging into `main`.

---

### App, Session, Confluence and ICT Repairs (Dec 30, 2026)
- **Owner request**: Work through everything still open without stopping, commit and push each finished piece to `validation`. `main` is not to be touched.
- **Investigated**: Every open entry in `docs/PROJECT_STATUS_AUDIT.md`. The duplicate class name had already been fixed.
- **Implemented**: Real startup log and timings, candle details on click, real session drawing (key `E`), panel cleared on removal, previous day/week/month from history, volatility from candle size, unbiased confluence, ICT checklist running and shown.
- **Removed**: `SentinelAppReplayController.mqh` (did nothing, and an indicator cannot control replay), the invented FPS, memory and confidence numbers.
- **Bug found by the new timings**: Every tick redrew every object. 17.5 ms per tick is now 0.75 ms.
- **Decision**: The ICT checklist's last condition repeated the confluence score. It now checks the discount or premium side of the dealing range.
- **Tests performed** (isolated MT5): 45 of 45 targets compile. Structure 23 of 23, modules 76 of 76, framework 19 of 19 on EURUSD and on gold. App checked on M5 and H1.
- **Not performed**: Installing in the owner's MT5, a live alert.
- **Committed**: `43125ba`.

---

### Reload Fix (Dec 30, 2026)
- **Owner request**: Same as above, continue with the next open item.
- **Problem**: After a reload or timeframe change, older order blocks and liquidity levels were missing.
- **Implemented**: `Framework/Context/HistoryReplay.mqh` feeds 3,000 old candles to Structure, Liquidity and Order Blocks together at start.
- **Result**: 22 simulated reloads, 12,687 candles. Order blocks differ on 0 (before 416), liquidity score on 226 (before 3,106).
- **Tests performed** (isolated MT5): 45 of 45 targets compile. Structure 23 of 23, modules 78 of 78, framework 19 of 19 on EURUSD and on gold. App checked on M5 and H1.
- **Not performed**: Installing in the owner's MT5, a live alert.
- **Committed**: `81b2678`.
- **Then**: Removed the last invented numbers (fixed confidence and volume in Liquidity, Order Flow, Zones and Features). Decision confidence is now the share of modules that delivered data. Tests: modules 79 of 79, the rest unchanged.
- **Committed**: `df0ba72`.

---

### ICT Models and Volume Profile (Dec 30, 2026)
- **Owner request**: Build the remaining features, install them, do everything without asking. The owner expects them to make entries more precise.
- **Tested first**: 11 ideas on M5 and M15, rules written before any result. None of 22 passed (`docs/NEW_IDEAS_TEST.md`).
- **Decision**: Built as chart information only. No score, alert or signal uses them.
- **Implemented**: `Engines/ICTModels`, `Engines/Volume/VolumeProfile.mqh`, `Visualization/ICTModelOverlay.mqh`, keys `M` and `V`, panel section "ICT MODELS". The start-up replay now includes gaps and these models.
- **Not built**: SMT divergence (needs a second market).
- **Tests performed** (isolated MT5): 46 of 46 targets compile. Structure 23 of 23, modules 96 of 96, framework 19 of 19 on EURUSD and on gold. App checked on M5, M15 and H1.
- **Installed and checked live** (Dec 30, 23:28, view only): The owner reloaded the app. The new version runs on XAUUSD.pc M15 and also ran on H1, with no error or warning in the log. The log shows `M`, `V` and `F` switching their layers. The alert is ON on M15 and OFF on H1. The volume layer was above the visible M15 price range (POC 3609.80, chart top about 3573), so `V` seemed to show nothing there.
- **Not performed**: A live alert has not been observed.
- **Next recommended task**: Watch the live alert on XAUUSD M5 for some days.

---

## Future Action Items & Developer Testing Protocol
- **Official Developer Environment Established**: All future framework testing, snapshot validation, and empirical analysis on XAUUSD historical data will be performed through `Apps/SentinelDeveloper/SentinelDeveloper.mq5`.
- Continue logging all user questions and feature requests in this file.









