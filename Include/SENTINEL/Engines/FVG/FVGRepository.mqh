//+------------------------------------------------------------------+
//|                                                FVGRepository.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "FVGTypes.mqh"

#define FVG_REPO_CAPACITY 100

/// @class CFVGRepository
/// @brief Holds the open gaps, oldest first.
class CFVGRepository
{
private:
   SFairValueGap m_gaps[FVG_REPO_CAPACITY];
   int           m_count;

public:
   CFVGRepository() : m_count(0)
   {
      Clear();
   }

   void Clear()
   {
      m_count = 0;
      for(int i = 0; i < FVG_REPO_CAPACITY; i++)
         m_gaps[i].Reset();
   }

   /// @brief Adds at the end. When full, the oldest entry makes room.
   void Add(const SFairValueGap &gap)
   {
      if(m_count >= FVG_REPO_CAPACITY)
         RemoveAt(0);
      m_gaps[m_count] = gap;
      m_count++;
   }

   void RemoveAt(int index)
   {
      if(index < 0 || index >= m_count) return;
      for(int i = index + 1; i < m_count; i++)
         m_gaps[i - 1] = m_gaps[i];
      m_count--;
      m_gaps[m_count].Reset();
   }

   int Count() const { return m_count; }

   bool Get(int index, SFairValueGap &out) const
   {
      if(index < 0 || index >= m_count) return false;
      out = m_gaps[index];
      return true;
   }

   bool Update(int index, const SFairValueGap &gap)
   {
      if(index < 0 || index >= m_count) return false;
      m_gaps[index] = gap;
      return true;
   }
};
