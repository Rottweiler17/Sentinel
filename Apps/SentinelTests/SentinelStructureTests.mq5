//+------------------------------------------------------------------+
//|                                      SentinelStructureTests.mq5  |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property copyright "Project SENTINEL Framework"
#property version   "1.00"
#property description "Runs the Structure Engine tests on fixed candles. Read-only: no trading functions."
#property strict

#include "../../Include/SENTINEL/Tests/StructureValidationTest.mqh"

void OnStart()
{
   CStructureValidationTest::RunAll();
}
