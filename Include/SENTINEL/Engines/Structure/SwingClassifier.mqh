//+------------------------------------------------------------------+
//|                                              SwingClassifier.mqh |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property strict

#include "StructureTypes.mqh"

/// @class CSwingClassifier
/// @brief Classifies swing pivot points into Major (External) or Minor (Internal) structure.
class CSwingClassifier
{
public:
   /// @brief Classifies a swing candidate against the previous major swing of the SAME type.
   /// @note barIndex must be a chronological bar number, not a series shift (a shift changes every bar).
   static bool IsMajorSwing(const SSwingPoint &candidate, const SSwingPoint &lastMajorSwing, int swingLength)
   {
      if(lastMajorSwing.type != candidate.type)
         return true; // No earlier major swing on this side yet

      // Higher high or lower low relative to last major swing confirms Major status
      if(candidate.type == SWING_TYPE_HIGH && candidate.price > lastMajorSwing.price)
         return true;
      if(candidate.type == SWING_TYPE_LOW && candidate.price < lastMajorSwing.price)
         return true;

      // Bar distance check
      return (MathAbs(candidate.barIndex - lastMajorSwing.barIndex) >= (swingLength * 2));
   }
};
