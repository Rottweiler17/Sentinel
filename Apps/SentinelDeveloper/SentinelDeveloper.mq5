//+------------------------------------------------------------------+
//|                                           SentinelDeveloper.mq5 |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property copyright "Project SENTINEL Framework"
#property link      "https://github.com/Rottweiler17/Sentinel"
#property version   "1.00"
#property indicator_chart_window
#property strict

#include "SentinelAppEngine.mqh"
#include "../../Include/SENTINEL/Framework/Decisions/ActivityAlert.mqh"

// Layers shown at start
input bool InpShowStructure   = true;  // [X] Show Market Structure Layer (Swings, BOS, CHOCH)
input bool InpShowLiquidity   = false; // [ ] Show Liquidity Layer
input bool InpShowOrderBlocks = false; // [ ] Show Order Blocks Layer
input bool InpShowFVG         = false; // [ ] Show Fair Value Gap Layer
input bool InpShowDealingRange = false; // [ ] Show Dealing Range Layer (premium, discount, OTE)
input bool InpShowSessions    = false; // [ ] Show Session Layer (session start, previous day high and low)
input bool InpShowICTModels   = false; // [ ] Show ICT Models Layer (breakers, Judas, opening gaps, 20-day range)
input bool InpShowVolume      = false; // [ ] Show Volume Profile Layer (previous day POC and value area)

input bool InpAlertOnActive    = true; // Pop-up when gold turns ACTIVE (M5 and M15 only)
input int  InpAlertWaitMinutes = 60;   // Minutes to wait before the next pop-up

// Application Instance
CSentinelAppEngine g_appEngine;
CActivityAlert     g_activityAlert;
bool               g_alertEnabled = false;

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
{
   EventSetTimer(1); // Set 1-second refresh timer for Developer Panel updates

   if(!g_appEngine.InitializeSubsystems(ChartID()))
   {
      Print("[SENTINEL-ERROR] SentinelDeveloper Application Initialization Failed!");
      return(INIT_FAILED);
   }

   // Initialize layer visibility from developer inputs
   if(g_appEngine.GetVisualizationEngine() != NULL)
   {
      g_appEngine.GetVisualizationEngine().SetLayerVisible(LAYER_STRUCTURE, InpShowStructure);
      g_appEngine.GetVisualizationEngine().SetLayerVisible(LAYER_LIQUIDITY, InpShowLiquidity);
      g_appEngine.GetVisualizationEngine().SetLayerVisible(LAYER_ORDER_BLOCKS, InpShowOrderBlocks);
      g_appEngine.GetVisualizationEngine().SetLayerVisible(LAYER_FVG, InpShowFVG);
      g_appEngine.GetVisualizationEngine().SetLayerVisible(LAYER_DEALING_RANGE, InpShowDealingRange);
      g_appEngine.GetVisualizationEngine().SetLayerVisible(LAYER_SESSIONS, InpShowSessions);
      g_appEngine.GetVisualizationEngine().SetLayerVisible(LAYER_ICT_MODELS, InpShowICTModels);
      g_appEngine.GetVisualizationEngine().SetLayerVisible(LAYER_VOLUME, InpShowVolume);
   }

   g_activityAlert.Initialize(InpAlertWaitMinutes);
   g_alertEnabled = InpAlertOnActive && CActivityGuide::IsSupportedTimeframe((ENUM_TIMEFRAMES)_Period) && CActivityGuide::IsSupportedSymbol(_Symbol);
   Print("[SENTINEL-INIT] Activity alert is ", (g_alertEnabled ? "ON" : "OFF"));

   Print("[SENTINEL-INIT] SentinelDeveloper Application Ready.");
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                       |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();
   g_appEngine.Shutdown();
   Comment(""); // Removes the panel
   Print("[SENTINEL-RUN] SentinelDeveloper Application Deinitialized cleanly.");
}

//+------------------------------------------------------------------+
//| Custom indicator iteration function                              |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   g_appEngine.ProcessTickCycle();

   if(g_alertEnabled)
   {
      SActivityReading activity = g_appEngine.GetActivity();
      if(g_activityAlert.IsDue(activity))
         Alert(CActivityAlert::Message(_Symbol, (ENUM_TIMEFRAMES)_Period, activity));
   }
   return(rates_total);
}

//+------------------------------------------------------------------+
//| ChartEvent function                                              |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
{
   g_appEngine.OnChartEvent(id, lparam, dparam, sparam);
}

//+------------------------------------------------------------------+
//| Timer function                                                   |
//+------------------------------------------------------------------+
void OnTimer()
{
   // Refresh Developer Panel telemetry
   SMarketContext context = g_appEngine.GetContext();
   SSentinelAppPerformanceMetrics perf = g_appEngine.GetPerformanceMetrics();
   SVisualizationSnapshot visSnap = g_appEngine.GetVisualizationSnapshot();

   string panelText = CSentinelAppMenu::FormatDeveloperPanel(context, g_appEngine.GetActivity(), g_appEngine.GetICTChecklist(), perf, visSnap);
   Comment(panelText);
}
//+------------------------------------------------------------------+
