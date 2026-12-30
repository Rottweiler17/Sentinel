//+------------------------------------------------------------------+
//|                                              ICTModelOverlay.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "../Engines/ICTModels/ICTModelTypes.mqh"
#include "ObjectPoolRenderer.mqh"

/// @class CICTModelOverlay
/// @brief Draws the ICT models layer and the volume profile layer.
class CICTModelOverlay
{
public:
   static void DrawModels(const SICTModelSnapshot &models, datetime now, const SColorPalette &palette, CObjectPoolRenderer &pool)
   {
      for(int i = 0; i < models.flippedCount; i++)
      {
         SFlippedZone zone = models.flipped[i];
         string name = (zone.isGap ? "Inverse FVG " : "Breaker ") + (zone.isUp ? "(+)" : "(-)");
         color  tint = Tint(zone.isUp, palette);
         Box(LAYER_ICT_MODELS, StringFormat("Flipped_%d", i), zone.flipTime, now, zone.upperPrice, zone.lowerPrice, tint, pool);
         Label(LAYER_ICT_MODELS, StringFormat("FlippedLabel_%d", i), zone.flipTime, zone.lowerPrice, name, tint, pool);
      }

      SDayModel day = models.day;
      if(day.asianHigh > 0.0)
      {
         datetime end = (datetime)MathMin((long)now, (long)day.dayStart + 10 * 3600);
         Box(LAYER_ICT_MODELS, "AsianRange", day.dayStart + 2 * 3600, end, day.asianHigh, day.asianLow, palette.textSecondary, pool);
         Label(LAYER_ICT_MODELS, "AsianRangeLabel", day.dayStart + 2 * 3600, day.asianHigh, "Asian range", palette.textSecondary, pool);
      }
      if(day.judasTime > 0)
         Label(LAYER_ICT_MODELS, "Judas", day.judasTime, day.judasLevel, day.judasDirection > 0 ? "Judas (+)" : "Judas (-)", Tint(day.judasDirection > 0, palette), pool);
      if(day.expansionTime > 0)
         Label(LAYER_ICT_MODELS, "Expansion", day.expansionTime, day.judasDirection > 0 ? day.asianHigh : day.asianLow, "PO3 expansion", Tint(day.judasDirection > 0, palette), pool);
      if(models.turtleSoup.direction != 0)
         Label(LAYER_ICT_MODELS, "TurtleSoup", models.turtleSoup.time, models.turtleSoup.price, models.turtleSoup.direction > 0 ? "Turtle Soup (+)" : "Turtle Soup (-)",
               Tint(models.turtleSoup.direction > 0, palette), pool);

      SSilverBullet bullet = models.silverBullet;
      if(bullet.gapTime >= day.dayStart && bullet.gapTime > 0)
      {
         Box(LAYER_ICT_MODELS, "SilverBullet", bullet.gapTime, bullet.windowStart + 3600, bullet.upperPrice, bullet.lowerPrice, palette.accent, pool);
         Label(LAYER_ICT_MODELS, "SilverBulletLabel", bullet.gapTime, bullet.upperPrice, bullet.direction > 0 ? "Silver Bullet (+)" : "Silver Bullet (-)", palette.accent, pool);
      }

      OpeningGap("New day gap", day.dayGap, now, palette, pool);
      if(day.weekGap.time != day.dayGap.time)
         OpeningGap("New week gap", day.weekGap, now, palette, pool);

      datetime from = now - now % 86400;
      Level(LAYER_ICT_MODELS, "20-day high", from, now, models.high20, palette.textSecondary, STYLE_DASHDOT, pool);
      Level(LAYER_ICT_MODELS, "20-day low", from, now, models.low20, palette.textSecondary, STYLE_DASHDOT, pool);
   }

   static void DrawProfile(const SVolumeProfile &profile, datetime now, const SColorPalette &palette, CObjectPoolRenderer &pool)
   {
      if(!profile.isReady) return;
      datetime from = now - now % 86400;
      Level(LAYER_VOLUME, "POC", from, now, profile.pointOfControl, palette.accent, STYLE_SOLID, pool);
      Level(LAYER_VOLUME, "Value high", from, now, profile.valueHigh, palette.textSecondary, STYLE_DOT, pool);
      Level(LAYER_VOLUME, "Value low", from, now, profile.valueLow, palette.textSecondary, STYLE_DOT, pool);
   }

private:
   static color Tint(bool isUp, const SColorPalette &palette) { return isUp ? palette.bullish : palette.bearish; }

   /// @brief Only while price has not come back to the previous close.
   static void OpeningGap(string name, const SOpeningGap &gap, datetime now, const SColorPalette &palette, CObjectPoolRenderer &pool)
   {
      if(gap.time == 0 || gap.isFilled || gap.open == gap.previousClose) return;
      Box(LAYER_ICT_MODELS, name, gap.time, now, MathMax(gap.open, gap.previousClose), MathMin(gap.open, gap.previousClose), palette.activeZone, pool);
      Label(LAYER_ICT_MODELS, name + "Label", gap.time, MathMax(gap.open, gap.previousClose), name, palette.activeZone, pool);
   }

   static void Box(ENUM_VISUALIZATION_LAYER layer, string tag, datetime from, datetime to, double upper, double lower, color tint, CObjectPoolRenderer &pool)
   {
      int box = pool.AcquireObject(layer, OBJ_RECTANGLE, tag);
      if(box >= 0)
         pool.SetObjectDetails(box, from, upper, to, lower, tint, 1, tag, STYLE_DOT);
   }

   static void Label(ENUM_VISUALIZATION_LAYER layer, string tag, datetime time, double price, string text, color tint, CObjectPoolRenderer &pool)
   {
      int label = pool.AcquireObject(layer, OBJ_TEXT, tag);
      if(label >= 0)
         pool.SetObjectDetails(label, time, price, 0, 0.0, tint, 1, text);
   }

   static void Level(ENUM_VISUALIZATION_LAYER layer, string name, datetime from, datetime to, double price, color tint, ENUM_LINE_STYLE style, CObjectPoolRenderer &pool)
   {
      if(price <= 0.0) return;
      int line = pool.AcquireObject(layer, OBJ_TREND, name);
      if(line >= 0)
         pool.SetObjectDetails(line, from, price, to, price, tint, 1, "", style);
      Label(layer, name + "Label", to, price, " " + name, tint, pool);
   }
};
