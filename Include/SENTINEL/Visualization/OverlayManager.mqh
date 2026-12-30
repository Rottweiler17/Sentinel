//+------------------------------------------------------------------+
//|                                               OverlayManager.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../Framework/Context/MarketContext.mqh"
#include "ObjectPoolRenderer.mqh"
#include "LayerManager.mqh"
#include "ThemeManager.mqh"
#include "ICTModelOverlay.mqh"

#define MAX_DRAWN_ZONES 10 ///< Newest order blocks and gaps shown at once, to keep the chart readable

/// @class COverlayManager
/// @brief Specific overlay renderer translating MarketContext snapshots into pooled chart objects.
class COverlayManager
{
public:
   /// @brief Renders analytical overlay graphics across active layers.
   static void RenderOverlays(const SMarketContext &context,
                              CLayerManager &layerManager,
                              const SColorPalette &palette,
                              CObjectPoolRenderer &pool)
   {
      datetime now = context.marketData.currentCandle.time; // Open time, so lines move once per candle and not on every tick
      if(now == 0) now = context.timestamp;
      if(now == 0) now = TimeCurrent();

      // 1. Structure Layer (Swing Highs/Lows, BOS/CHOCH)
      if(layerManager.IsLayerVisible(LAYER_STRUCTURE))
      {
         // A. Render Swing Highs and Swing Lows from recentSwings buffer
         for(int s = 0; s < context.structure.recentSwingsCount; s++)
         {
            SSwingPoint sw = context.structure.recentSwings[s];
            if(sw.time == 0 || sw.price == 0.0) continue;

            if(sw.type == SWING_TYPE_HIGH)
            {
               // Text Label above swing high
               int textIdx = pool.AcquireObject(LAYER_STRUCTURE, OBJ_TEXT, StringFormat("SH_%d", s));
               if(textIdx >= 0)
               {
                  string labelText = StringFormat("SH  %.2f", sw.price);
                  pool.SetObjectDetails(textIdx, sw.time, sw.price + 5.0*_Point, 0, 0.0, palette.bearish, 1, labelText);
               }

               // Horizontal Line level
               int lineIdx = pool.AcquireObject(LAYER_STRUCTURE, OBJ_TREND, StringFormat("SHLine_%d", s));
               if(lineIdx >= 0)
               {
                  datetime endTime = (sw.isBroken && sw.breakTime > sw.time) ? sw.breakTime : now;
                  pool.SetObjectDetails(lineIdx, sw.time, sw.price, endTime, sw.price, palette.bearish, 1, "");
               }
            }
            else if(sw.type == SWING_TYPE_LOW)
            {
               // Text Label below swing low
               int textIdx = pool.AcquireObject(LAYER_STRUCTURE, OBJ_TEXT, StringFormat("SL_%d", s));
               if(textIdx >= 0)
               {
                  string labelText = StringFormat("SL  %.2f", sw.price);
                  pool.SetObjectDetails(textIdx, sw.time, sw.price - 5.0*_Point, 0, 0.0, palette.bullish, 1, labelText);
               }

               // Horizontal Line level
               int lineIdx = pool.AcquireObject(LAYER_STRUCTURE, OBJ_TREND, StringFormat("SLLine_%d", s));
               if(lineIdx >= 0)
               {
                  datetime endTime = (sw.isBroken && sw.breakTime > sw.time) ? sw.breakTime : now;
                  pool.SetObjectDetails(lineIdx, sw.time, sw.price, endTime, sw.price, palette.bullish, 1, "");
               }
            }
         }

         // B. Render Break of Structure (BOS)
         for(int b = 0; b < context.structure.recentBOSCount; b++)
         {
            SBOSData bos = context.structure.recentBOS[b];
            if(bos.time == 0 || bos.breakPrice == 0.0) continue;

            color bosColor = (bos.type == BREAK_BOS_BULLISH ? palette.bullish : palette.bearish);

            int bosTextIdx = pool.AcquireObject(LAYER_STRUCTURE, OBJ_TEXT, StringFormat("BOS_%d", b));
            if(bosTextIdx >= 0)
            {
               string bosLabel = (bos.type == BREAK_BOS_BULLISH ? "BOS (+)" : "BOS (-)");
               pool.SetObjectDetails(bosTextIdx, bos.time, bos.breakPrice, 0, 0.0, bosColor, 2, bosLabel);
            }
         }

         // C. Render Change of Character (CHOCH)
         for(int c = 0; c < context.structure.recentCHOCHCount; c++)
         {
            SCHOCHData choch = context.structure.recentCHOCH[c];
            if(choch.time == 0 || choch.breakPrice == 0.0) continue;

            color chochColor = palette.activeZone;

            int chochTextIdx = pool.AcquireObject(LAYER_STRUCTURE, OBJ_TEXT, StringFormat("CHOCH_%d", c));
            if(chochTextIdx >= 0)
            {
               string chochLabel = (choch.type == BREAK_CHOCH_BULLISH ? "CHOCH (+)" : "CHOCH (-)");
               pool.SetObjectDetails(chochTextIdx, choch.time, choch.breakPrice, 0, 0.0, chochColor, 2, chochLabel);
            }
         }
      }

      // 2. Liquidity Layer (BSL/SSL Sweeps)
      if(layerManager.IsLayerVisible(LAYER_LIQUIDITY))
      {
         SLiquiditySweep sweep = context.liquidity.latestSweep; // Drawn on the candle that made it
         if(sweep.sweepType == SWEEP_BULLISH)
         {
            int objIdx = pool.AcquireObject(LAYER_LIQUIDITY, OBJ_ARROW_UP, "SSLSweep");
            if(objIdx >= 0)
               pool.SetObjectDetails(objIdx, sweep.sweepTime, sweep.sweepPrice, 0, 0.0, palette.bullish, 2, "Bullish Sweep");
         }
         if(sweep.sweepType == SWEEP_BEARISH)
         {
            int objIdx = pool.AcquireObject(LAYER_LIQUIDITY, OBJ_ARROW_DOWN, "BSLSweep");
            if(objIdx >= 0)
               pool.SetObjectDetails(objIdx, sweep.sweepTime, sweep.sweepPrice, 0, 0.0, palette.bearish, 2, "Bearish Sweep");
         }
      }

      // 3. Order Block Layer (Bullish/Bearish OBs)
      if(layerManager.IsLayerVisible(LAYER_ORDER_BLOCKS))
      {
         int shown = MathMin(context.orderBlocks.activeBlocksCount, MAX_DRAWN_ZONES);
         for(int i = 0; i < shown; i++)
         {
            SOrderBlock block = context.orderBlocks.activeBlocks[i];
            int objIdx = pool.AcquireObject(LAYER_ORDER_BLOCKS, OBJ_RECTANGLE, StringFormat("OB_%d", i));
            if(objIdx >= 0)
               pool.SetObjectDetails(objIdx, block.creationTime, block.upperPrice, now, block.lowerPrice,
                                     (block.direction == ORDERBLOCK_BULLISH ? palette.bullish : palette.bearish), 2, "Order Block");
         }
      }

      // 4. Fair Value Gap Layer (FVG)
      if(layerManager.IsLayerVisible(LAYER_FVG))
      {
         int shown = MathMin(context.fairValueGaps.activeGapsCount, MAX_DRAWN_ZONES);
         for(int i = 0; i < shown; i++)
         {
            SFairValueGap gap = context.fairValueGaps.activeGaps[i];
            int objIdx = pool.AcquireObject(LAYER_FVG, OBJ_RECTANGLE, StringFormat("FVG_%d", i));
            if(objIdx >= 0)
               pool.SetObjectDetails(objIdx, gap.creationTime, gap.upperPrice, now, gap.lowerPrice,
                                     (gap.direction == FVG_BULLISH ? palette.bullish : palette.bearish), 1, "Fair Value Gap");

            int middle = pool.AcquireObject(LAYER_FVG, OBJ_TREND, StringFormat("FVGMiddle_%d", i)); // Consequent encroachment
            if(middle >= 0)
               pool.SetObjectDetails(middle, gap.creationTime, gap.midPrice, now, gap.midPrice, palette.textSecondary, 1, "", STYLE_DOT);
         }
      }

      // 5. Dealing Range Layer (premium, discount, equilibrium, OTE)
      if(layerManager.IsLayerVisible(LAYER_DEALING_RANGE) && context.dealingRange.isActive)
         DrawDealingRange(context.dealingRange, now, palette, pool);

      // 6. Session Layer
      if(layerManager.IsLayerVisible(LAYER_SESSIONS))
         DrawSession(context.session, now, palette, pool);

      // 7. ICT models and volume profile layers
      if(layerManager.IsLayerVisible(LAYER_ICT_MODELS))
         CICTModelOverlay::DrawModels(context.ictModels, now, palette, pool);
      if(layerManager.IsLayerVisible(LAYER_VOLUME))
         CICTModelOverlay::DrawProfile(context.ictModels.previousDay, now, palette, pool);
   }

private:
   /// @brief Start of the running session, and the previous day's high and low.
   static void DrawSession(const SSessionSnapshot &session, datetime now, const SColorPalette &palette, CObjectPoolRenderer &pool)
   {
      if(session.sessionOpenTime > 0)
      {
         int start = pool.AcquireObject(LAYER_SESSIONS, OBJ_VLINE, "SessionStart");
         if(start >= 0)
            pool.SetObjectDetails(start, session.sessionOpenTime, 0.0, 0, 0.0, palette.textSecondary, 1, "Session start", STYLE_DOT);
      }

      datetime dayStart = now - now % 86400;
      DrawDayLevel(dayStart, now, session.referenceLevels.prevDayHigh, "Previous day high", palette, pool);
      DrawDayLevel(dayStart, now, session.referenceLevels.prevDayLow, "Previous day low", palette, pool);
   }

   static void DrawDayLevel(datetime from, datetime to, double price, string name, const SColorPalette &palette, CObjectPoolRenderer &pool)
   {
      if(price <= 0.0) return;
      int line = pool.AcquireObject(LAYER_SESSIONS, OBJ_TREND, name);
      if(line >= 0)
         pool.SetObjectDetails(line, from, price, to, price, palette.textSecondary, 1, "", STYLE_DASH);
      int label = pool.AcquireObject(LAYER_SESSIONS, OBJ_TEXT, name + "Label");
      if(label >= 0)
         pool.SetObjectDetails(label, to, price, 0, 0.0, palette.textSecondary, 1, " " + name);
   }

   static void DrawDealingRange(const SDealingRange &range, datetime now, const SColorPalette &palette, CObjectPoolRenderer &pool)
   {
      double middle = range.Equilibrium();
      DrawBox(range.startTime, now, range.high, middle, palette.bearish, 1, "Premium", pool);
      DrawBox(range.startTime, now, middle, range.low, palette.bullish, 1, "Discount", pool);
      DrawBox(range.startTime, now, range.OTEUpper(), range.OTELower(), palette.accent, 2, "OTE", pool);

      // One label per level, so they stay apart
      DrawLabel(now, range.high, "Premium", palette.bearish, pool);
      DrawLabel(now, range.low, "Discount", palette.bullish, pool);
      DrawLabel(now, (range.OTEUpper() + range.OTELower()) / 2.0, "OTE", palette.accent, pool);

      int line = pool.AcquireObject(LAYER_DEALING_RANGE, OBJ_TREND, "EquilibriumLine");
      if(line >= 0)
         pool.SetObjectDetails(line, range.startTime, middle, now, middle, palette.textPrimary, 1, "", STYLE_DASH);
      DrawLabel(now, middle, "Equilibrium", palette.textPrimary, pool);
   }

   static void DrawBox(datetime from, datetime to, double upper, double lower, color boxColor, int width, string name, CObjectPoolRenderer &pool)
   {
      int box = pool.AcquireObject(LAYER_DEALING_RANGE, OBJ_RECTANGLE, name);
      if(box >= 0)
         pool.SetObjectDetails(box, from, upper, to, lower, boxColor, width, name);
   }

   static void DrawLabel(datetime time, double price, string text, color textColor, CObjectPoolRenderer &pool)
   {
      int label = pool.AcquireObject(LAYER_DEALING_RANGE, OBJ_TEXT, text + "Label");
      if(label >= 0)
         pool.SetObjectDetails(label, time, price, 0, 0.0, textColor, 1, " " + text);
   }
};
