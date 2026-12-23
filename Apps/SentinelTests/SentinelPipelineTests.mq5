//+------------------------------------------------------------------+
//|                                       SentinelPipelineTests.mq5  |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property copyright "Project SENTINEL Framework"
#property version   "1.00"
#property description "Tests the Data, Context, Zone, Volume, OrderFlow, Feature and Decision modules. Read-only: no trading functions."
#property strict

#include "../../Include/SENTINEL/Tests/PipelineValidationTest.mqh"

void OnStart()
{
   CPipelineValidationTest::RunAll();
}
