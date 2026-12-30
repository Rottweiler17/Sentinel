//+------------------------------------------------------------------+
//|                                         OrderBlockRepository.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "OrderBlockTypes.mqh"

#define ORDERBLOCK_REPO_CAPACITY 100

/// @class COrderBlockRepository
/// @brief Holds the standing order blocks, oldest first.
class COrderBlockRepository
{
private:
   SOrderBlock m_blocks[ORDERBLOCK_REPO_CAPACITY];
   int         m_count;

public:
   COrderBlockRepository() : m_count(0)
   {
      Clear();
   }

   void Clear()
   {
      m_count = 0;
      for(int i = 0; i < ORDERBLOCK_REPO_CAPACITY; i++)
         m_blocks[i].Reset();
   }

   /// @brief Adds at the end. When full, the oldest entry makes room.
   void Add(const SOrderBlock &block)
   {
      if(m_count >= ORDERBLOCK_REPO_CAPACITY)
         RemoveAt(0);
      m_blocks[m_count] = block;
      m_count++;
   }

   void RemoveAt(int index)
   {
      if(index < 0 || index >= m_count) return;
      for(int i = index + 1; i < m_count; i++)
         m_blocks[i - 1] = m_blocks[i];
      m_count--;
      m_blocks[m_count].Reset();
   }

   /// @brief True if this candle already made a block. Two breaks can start from the same candle.
   bool Contains(datetime creationTime, ENUM_ORDERBLOCK_DIRECTION direction) const
   {
      for(int i = 0; i < m_count; i++)
         if(m_blocks[i].creationTime == creationTime && m_blocks[i].direction == direction)
            return true;
      return false;
   }

   int Count() const { return m_count; }

   bool Get(int index, SOrderBlock &out) const
   {
      if(index < 0 || index >= m_count) return false;
      out = m_blocks[index];
      return true;
   }

   bool Update(int index, const SOrderBlock &block)
   {
      if(index < 0 || index >= m_count) return false;
      m_blocks[index] = block;
      return true;
   }
};
