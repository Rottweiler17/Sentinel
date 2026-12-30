//+------------------------------------------------------------------+
//|                                           ObjectPoolRenderer.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "VisualizationTypes.mqh"
#include "ChartObjectManager.mqh"

#define MAX_OBJECT_POOL_SIZE 500

/// @class CObjectPoolRenderer
/// @brief Recycles chart graphic elements in memory pool to prevent dynamic allocation overhead.
class CObjectPoolRenderer
{
private:
   SRenderObject m_pool[MAX_OBJECT_POOL_SIZE];
   int           m_activeCount;
   long          m_chartId;
   SRenderObject m_drawn[];        ///< Objects put on the chart by the previous flush

   bool IsActiveName(const string name, int likelyIndex) const
   {
      if(likelyIndex < m_activeCount && m_pool[likelyIndex].name == name)
         return true; // Usual case: same layout as the previous frame
      for(int i = 0; i < m_activeCount; i++)
         if(m_pool[i].name == name)
            return true;
      return false;
   }

public:
   CObjectPoolRenderer() : m_activeCount(0), m_chartId(0)
   {
      ClearPool();
   }

   ~CObjectPoolRenderer()
   {
      Purge();
   }

   /// @brief Initializes chart ID.
   void Initialize(long chartId)
   {
      m_chartId = chartId;
      ClearPool();
   }

   /// @brief Clears pool state.
   void ClearPool()
   {
      m_activeCount = 0;
      for(int i = 0; i < MAX_OBJECT_POOL_SIZE; i++)
         m_pool[i].Reset();
   }

   /// @brief Acquires an object from the pool.
   int AcquireObject(ENUM_VISUALIZATION_LAYER layer, ENUM_OBJECT objType, string tag)
   {
      if(m_activeCount >= MAX_OBJECT_POOL_SIZE)
         return -1;

      int idx = m_activeCount++;
      m_pool[idx].Reset();
      m_pool[idx].layer      = layer;
      m_pool[idx].objectType = objType;
      m_pool[idx].active     = true;
      m_pool[idx].name       = CChartObjectManager::FormatObjectName(layer, idx, tag);
      return idx;
   }

   /// @brief Gets pointer to object at index.
   bool SetObjectDetails(int idx, datetime t1, double p1, datetime t2, double p2, color c, int w = 1, string text = "", ENUM_LINE_STYLE style = STYLE_SOLID)
   {
      if(idx < 0 || idx >= m_activeCount)
         return false;

      m_pool[idx].time1    = t1;
      m_pool[idx].price1   = p1;
      m_pool[idx].time2    = t2;
      m_pool[idx].price2   = p2;
      m_pool[idx].objColor = c;
      m_pool[idx].width    = w;
      m_pool[idx].text     = text;
      m_pool[idx].style    = style;
      return true;
   }

   /// @brief Sends new and changed objects to the chart and removes those no longer in use. Chart calls are slow, so unchanged ones are skipped.
   void Flush()
   {
      int drawnCount = ArraySize(m_drawn);
      for(int d = 0; d < drawnCount; d++)
      {
         if(!IsActiveName(m_drawn[d].name, d))
            CChartObjectManager::DeleteObject(m_chartId, m_drawn[d].name);
      }

      ArrayResize(m_drawn, m_activeCount, MAX_OBJECT_POOL_SIZE);
      for(int i = 0; i < m_activeCount; i++)
      {
         if(i < drawnCount && m_drawn[i].IsSame(m_pool[i]))
            continue;
         m_drawn[i] = m_pool[i];
         if(!CChartObjectManager::RenderObject(m_chartId, m_pool[i]))
            m_drawn[i].Reset(); // Not on the chart, so try again next time
      }
   }

   /// @brief Removes all objects.
   void Purge()
   {
      CChartObjectManager::PurgeAll(m_chartId);
      ArrayResize(m_drawn, 0);
      ClearPool();
   }

   /// @brief Returns active pooled object count.
   int GetActiveCount() const { return m_activeCount; }

   /// @brief Returns pool capacity.
   int GetPoolSize() const { return MAX_OBJECT_POOL_SIZE; }
};
