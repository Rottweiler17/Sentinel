//+------------------------------------------------------------------+
//|                                           FlippedZoneTracker.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "ICTModelTypes.mqh"
#include "../OrderBlock/OrderBlockSnapshot.mqh"
#include "../FVG/FVGSnapshot.mqh"

#define FLIPPED_CAPACITY    400
#define FLIPPED_MAX_CANDLES 500

/// @class CFlippedZoneTracker
/// @brief Follows order blocks and gaps from birth, also after their own engine dropped them as used up, until price closes through.
class CFlippedZoneTracker
{
private:
   SFlippedZone m_zones[]; ///< Oldest first

public:
   void Reset() { ArrayResize(m_zones, 0); }

   /// @brief Applies one closed candle. Call before adding the zones that this candle created.
   void ApplyCandle(const SBarData &candle)
   {
      int kept = 0;
      int size = ArraySize(m_zones);
      for(int i = 0; i < size; i++)
      {
         SFlippedZone zone = m_zones[i];
         if(!Update(candle, zone)) continue;
         m_zones[kept] = zone;
         kept++;
      }
      ArrayResize(m_zones, kept, FLIPPED_CAPACITY);
   }

   /// @param age Candles since the zone was created. Only zones of exactly this age are added.
   void AddNew(const SOrderBlockSnapshot &blocks, const SFVGSnapshot &gaps, int age)
   {
      for(int i = blocks.activeBlocksCount - 1; i >= 0; i--)
         if(blocks.activeBlocks[i].ageCandles == age)
            Add(false, blocks.activeBlocks[i].direction == ORDERBLOCK_BULLISH, blocks.activeBlocks[i].upperPrice, blocks.activeBlocks[i].lowerPrice, blocks.activeBlocks[i].creationTime);
      for(int i = gaps.activeGapsCount - 1; i >= 0; i--)
         if(gaps.activeGaps[i].ageCandles == age)
            Add(true, gaps.activeGaps[i].direction == FVG_BULLISH, gaps.activeGaps[i].upperPrice, gaps.activeGaps[i].lowerPrice, gaps.activeGaps[i].creationTime);
   }

   void Fill(SICTModelSnapshot &snapshot) const
   {
      snapshot.flippedCount = 0;
      snapshot.breakerCount    = FillKind(false, snapshot);
      snapshot.inverseGapCount = FillKind(true, snapshot);
   }

   int Count() const { return ArraySize(m_zones); }

   bool Get(int index, SFlippedZone &zone) const
   {
      if(index < 0 || index >= ArraySize(m_zones)) return false;
      zone = m_zones[index];
      return true;
   }

private:
   /// @return False when the zone is finished.
   static bool Update(const SBarData &candle, SFlippedZone &zone)
   {
      zone.ageCandles++;
      bool isClosedThrough = zone.isUp ? candle.close < zone.lowerPrice : candle.close > zone.upperPrice;
      if(isClosedThrough)
      {
         if(zone.isFlipped) return false;
         zone.isFlipped  = true;
         zone.isUp       = !zone.isUp;
         zone.flipTime   = candle.time;
         zone.ageCandles = 0;
         return true;
      }
      if(zone.ageCandles >= FLIPPED_MAX_CANDLES)
         return false;
      if(!zone.isFlipped)
         return true;

      bool isTouching = zone.isUp ? candle.low <= zone.upperPrice : candle.high >= zone.lowerPrice;
      if(isTouching && !zone.isTouching)
         zone.touchCount++;
      zone.isTouching = isTouching;
      return true;
   }

   void Add(bool isGap, bool isUp, double upper, double lower, datetime creationTime)
   {
      int size = ArraySize(m_zones);
      if(size >= FLIPPED_CAPACITY)
      {
         ArrayRemove(m_zones, 0, 1);
         size--;
      }
      ArrayResize(m_zones, size + 1, FLIPPED_CAPACITY);
      m_zones[size].Reset();
      m_zones[size].isGap        = isGap;
      m_zones[size].isUp         = isUp;
      m_zones[size].upperPrice   = upper;
      m_zones[size].lowerPrice   = lower;
      m_zones[size].creationTime = creationTime;
   }

   /// @brief Newest flips first. Zones flip in any order, so the newest are searched for.
   int FillKind(bool isGap, SICTModelSnapshot &snapshot) const
   {
      int standing = 0;
      int first    = snapshot.flippedCount;
      for(int i = ArraySize(m_zones) - 1; i >= 0; i--)
      {
         if(!m_zones[i].isFlipped || m_zones[i].isGap != isGap) continue;
         standing++;
         int place = snapshot.flippedCount;
         while(place > first && snapshot.flipped[place - 1].flipTime < m_zones[i].flipTime) place--;
         if(place >= first + MAX_FLIPPED_SHOWN) continue;
         snapshot.flippedCount = MathMin(snapshot.flippedCount + 1, first + MAX_FLIPPED_SHOWN);
         for(int k = snapshot.flippedCount - 1; k > place; k--)
            snapshot.flipped[k] = snapshot.flipped[k - 1];
         snapshot.flipped[place] = m_zones[i];
      }
      return standing;
   }
};
