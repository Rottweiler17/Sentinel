//+------------------------------------------------------------------+
//|                                             SentinelAppEngine.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../../Include/SENTINEL/Framework/Context/MarketContext.mqh"
#include "../../Include/SENTINEL/Engines/Structure/StructureEngine.mqh"
#include "../../Include/SENTINEL/Engines/Liquidity/LiquidityEngine.mqh"
#include "../../Include/SENTINEL/Engines/Session/SessionEngine.mqh"
#include "../../Include/SENTINEL/Engines/State/MarketStateEngine.mqh"
#include "../../Include/SENTINEL/Engines/OrderBlock/OrderBlockEngine.mqh"
#include "../../Include/SENTINEL/Engines/FVG/FVGEngine.mqh"
#include "../../Include/SENTINEL/Engines/DealingRange/DealingRangeEngine.mqh"
#include "../../Include/SENTINEL/Engines/ICTModels/ICTModelEngine.mqh"
#include "../../Include/SENTINEL/Engines/Confluence/ConfluenceEngine.mqh"
#include "../../Include/SENTINEL/Framework/Decisions/ActivityGuide.mqh"
#include "../../Include/SENTINEL/Framework/Context/HistoryReplay.mqh"
#include "../../Include/SENTINEL/Visualization/VisualizationEngine.mqh"
#include "../../Include/SENTINEL/Strategies/ICT/ICTValidationModule.mqh"

#include "SentinelAppLogger.mqh"
#include "SentinelAppPerformanceTracker.mqh"
#include "SentinelAppMenu.mqh"

#define APP_REPLAY_CANDLES 3000 ///< History worked through at start

/// @class CSentinelAppEngine
/// @brief Main lifecycle facade class for Sentinel Developer Application.
class CSentinelAppEngine
{
private:
   SMarketContext                 m_context;
   CStructureEngine               m_structureEngine;
   CLiquidityEngine               m_liquidityEngine;
   CSessionEngine                 m_sessionEngine;
   CMarketStateEngine             m_marketStateEngine;
   COrderBlockEngine              m_orderBlockEngine;
   CFVGEngine                     m_fvgEngine;
   CConfluenceEngine              m_confluenceEngine;
   CActivityGuide                 m_activityGuide;
   CDealingRangeEngine            m_dealingRangeEngine;
   CICTModelEngine                m_ictModelEngine;
   CVisualizationEngine           m_visualizationEngine;
   CICTValidationModule           m_ictValidationModule;
   SICTValidationSnapshot         m_ictChecklist;

   CSentinelAppPerformanceTracker m_perfTracker;
   ulong                          m_sequenceNumber;
   bool                           m_initialized;
   bool                           m_isHistoryReplayed;

public:
   CSentinelAppEngine() : m_sequenceNumber(0), m_initialized(false), m_isHistoryReplayed(false)
   {
      m_context.Reset();
      m_ictChecklist.Reset();
   }

   ~CSentinelAppEngine()
   {
      Shutdown();
   }

   /// @brief Starts every engine. One failure stops the application.
   bool InitializeSubsystems(long chartId)
   {
      ulong startTime = GetMicrosecondCount();
      m_initialized = true; // Lets Shutdown clean up after a partial start

      bool success = Start(m_structureEngine);
      success &= Start(m_liquidityEngine);
      success &= Start(m_sessionEngine);
      success &= Start(m_marketStateEngine);
      success &= Start(m_orderBlockEngine);
      success &= Start(m_fvgEngine);
      success &= Start(m_dealingRangeEngine);
      success &= Start(m_ictModelEngine);
      if(!success)
      {
         Shutdown();
         return false;
      }

      m_confluenceEngine.Reset();
      m_activityGuide.Initialize();
      m_visualizationEngine.Initialize(chartId);
      CSentinelAppLogger::Log(LOG_CAT_INIT, StringFormat("All engines started in %.2f ms", (GetMicrosecondCount() - startTime) / 1000.0));
      return true;
   }

   /// @brief Main execution entrypoint for incoming ticks.
   bool ProcessTickCycle()
   {
      if(!m_initialized)
         return false;

      ulong startTime = GetMicrosecondCount();

      // 1. Update Market Data Snapshot
      m_context.sequenceNumber = ++m_sequenceNumber;
      m_context.timestamp      = (datetime)SymbolInfoInteger(_Symbol, SYMBOL_TIME); // This chart's own clock
      if(m_context.timestamp == 0)
         m_context.timestamp   = TimeCurrent();
      m_context.marketData.sequenceNumber      = m_sequenceNumber;
      m_context.marketData.time                = m_context.timestamp;
      m_context.marketData.bid                 = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      m_context.marketData.ask                 = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      m_context.marketData.spread              = (int)MathRound((m_context.marketData.ask - m_context.marketData.bid) / _Point);
      m_context.marketData.symbol              = _Symbol;
      m_context.marketData.timeframe           = (ENUM_TIMEFRAMES)_Period;
      m_context.marketData.periodSeconds       = PeriodSeconds(_Period);
      m_context.marketData.digits              = _Digits;
      m_context.marketData.point               = _Point;
      m_context.marketData.tickSize            = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      if(CopyRates(_Symbol, _Period, 0, 2, rates) != 2)
         return false; // History not ready; retried on the next tick
      CopyBar(rates[0], m_context.marketData.currentCandle);
      CopyBar(rates[1], m_context.marketData.previousCandle);

      if(!m_isHistoryReplayed)
      {
         m_isHistoryReplayed = CHistoryReplay::Run(m_context, APP_REPLAY_CANDLES, m_structureEngine, m_liquidityEngine, m_orderBlockEngine, m_fvgEngine, m_ictModelEngine);
         if(!m_isHistoryReplayed) return false; // Retried on the next tick
      }

      // 2. Process Structure Engine
      m_structureEngine.ProcessStructure(m_context.marketData);
      m_context.structure = m_structureEngine.GetSnapshot();

      // 3. Process Liquidity Engine
      m_liquidityEngine.ProcessLiquidity(m_context.marketData, m_context.structure);
      m_context.liquidity = m_liquidityEngine.GetSnapshot();

      // 4. Process Session Engine
      m_sessionEngine.ProcessSession(m_context);
      m_context.session = m_sessionEngine.GetSnapshot();

      // 5. Process Market State Engine
      m_marketStateEngine.ProcessState(m_context);
      m_context.state = m_marketStateEngine.GetSnapshot();

      // 6. Process Order Block Engine
      m_orderBlockEngine.ProcessOrderBlocks(m_context);
      SOrderBlockSnapshot obSnap;
      if(m_orderBlockEngine.GetSnapshot(obSnap))
         m_context.orderBlocks = obSnap;

      // 7. Process FVG Engine
      m_fvgEngine.ProcessFVGs(m_context);
      SFVGSnapshot fvgSnap;
      if(m_fvgEngine.GetSnapshot(fvgSnap))
         m_context.fairValueGaps = fvgSnap;

      // 8. Process Confluence Engine
      SConfluenceSnapshot confluenceSnap;
      if(m_confluenceEngine.Evaluate(m_context, confluenceSnap))
         m_context.confluence = confluenceSnap;

      // 9. Activity guide: separate from the confluence above
      m_activityGuide.Update(m_context);

      m_dealingRangeEngine.ProcessDealingRange(m_context);
      m_context.dealingRange = m_dealingRangeEngine.GetRange();

      m_ictModelEngine.ProcessModels(m_context);
      m_context.ictModels = m_ictModelEngine.GetSnapshot();

      m_ictValidationModule.ValidateContext(m_context, m_ictChecklist);

      // 10. Update Developer Visualization
      ulong drawTime = GetMicrosecondCount();
      m_visualizationEngine.Render(m_context);
      ulong endTime = GetMicrosecondCount();

      m_perfTracker.RecordTickCompletion((endTime - startTime) / 1000.0, m_visualizationEngine.GetSnapshot().totalActiveObjects, (endTime - drawTime) / 1000.0);

      return true;
   }

   /// @brief Redraws immediately after a layer toggle instead of waiting for the next tick.
   void RefreshVisuals()
   {
      m_visualizationEngine.Render(m_context);
      ChartRedraw();
   }

   static void CopyBar(const MqlRates &rate, SBarData &bar)
   {
      bar.time        = rate.time;
      bar.open        = rate.open;
      bar.high        = rate.high;
      bar.low         = rate.low;
      bar.close       = rate.close;
      bar.tick_volume = rate.tick_volume;
      bar.spread      = rate.spread;
      bar.real_volume = rate.real_volume;
   }

   /// @brief Handles layer keys, and candle clicks.
   bool OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
   {
      if(id == CHARTEVENT_KEYDOWN)
      {
         string name;
         ENUM_VISUALIZATION_LAYER layer = LayerForKey((int)lparam, name);
         if(layer == LAYER_COUNT) return false;

         bool show = !m_visualizationEngine.GetSnapshot().layerActive[layer];
         m_visualizationEngine.SetLayerVisible(layer, show);
         RefreshVisuals();
         PrintFormat("[SENTINEL-TOGGLE] %s Overlay %s", name, (show ? "ENABLED" : "DISABLED"));
         return true;
      }

      bool isHandled = m_visualizationEngine.OnChartEvent(id, lparam, dparam, sparam);
      if(isHandled) RefreshVisuals();
      return isHandled;
   }

   /// @brief Graceful shutdown of visualization, framework, and caches.
   void Shutdown()
   {
      if(m_initialized)
      {
         CSentinelAppLogger::Log(LOG_CAT_RUNTIME, "Shutting down Sentinel Developer Application...");
         m_visualizationEngine.Purge();
         m_structureEngine.Shutdown();
         m_liquidityEngine.Shutdown();
         m_sessionEngine.Shutdown();
         m_marketStateEngine.Shutdown();
         m_orderBlockEngine.Shutdown();
         m_fvgEngine.Shutdown();
         m_confluenceEngine.Reset();
         m_activityGuide.Shutdown();
         m_dealingRangeEngine.Shutdown();
         m_ictModelEngine.Shutdown();
         m_context.Reset();
         m_ictChecklist.Reset();
         m_initialized       = false;
         m_isHistoryReplayed = false;
         CSentinelAppLogger::Log(LOG_CAT_RUNTIME, "Shutdown Complete.");
      }
   }

   /// @brief Gets MarketContext reference.
   SMarketContext GetContext() const { return m_context; }

   /// @brief Gets the activity level of the last closed candle.
   SActivityReading GetActivity() const { return m_activityGuide.GetReading(); }

   /// @brief Gets the ICT checklist of the last tick.
   SICTValidationSnapshot GetICTChecklist() const { return m_ictChecklist; }

   /// @brief Gets Performance Tracker metrics.
   SSentinelAppPerformanceMetrics GetPerformanceMetrics() const { return m_perfTracker.GetMetrics(); }

   /// @brief Gets Visualization Engine snapshot.
   SVisualizationSnapshot GetVisualizationSnapshot() const { return m_visualizationEngine.GetSnapshot(); }

   /// @brief Gets Visualization Engine pointer.
   CVisualizationEngine* GetVisualizationEngine() { return GetPointer(m_visualizationEngine); }

private:
   static bool Start(CBaseEngine &engine)
   {
      ulong startTime = GetMicrosecondCount();
      bool  success   = engine.Initialize(NULL, NULL);
      string name     = engine.GetName();
      CSentinelAppLogger::LogInitSubsystem(name, success, (GetMicrosecondCount() - startTime) / 1000.0);
      return success;
   }

   /// @return LAYER_COUNT if the key belongs to no layer
   static ENUM_VISUALIZATION_LAYER LayerForKey(int key, string &name)
   {
      switch(key)
      {
         case 'S': name = "Market Structure"; return LAYER_STRUCTURE;
         case 'L': name = "Liquidity";        return LAYER_LIQUIDITY;
         case 'O': name = "Order Blocks";     return LAYER_ORDER_BLOCKS;
         case 'F': name = "Fair Value Gaps";  return LAYER_FVG;
         case 'D': name = "Dealing Range";    return LAYER_DEALING_RANGE;
         case 'E': name = "Sessions";         return LAYER_SESSIONS;
         case 'M': name = "ICT Models";       return LAYER_ICT_MODELS;
         case 'V': name = "Volume Profile";   return LAYER_VOLUME;
      }
      name = "";
      return LAYER_COUNT;
   }
};
