//+------------------------------------------------------------------+
//|                                      SentinelFrameworkTests.mq5  |
//|                                                 Project SENTINEL |
//+------------------------------------------------------------------+
#property copyright "Project SENTINEL Framework"
#property version   "1.00"
#property description "Runs the original phase tests. Needs a chart with history. Read-only: no trading functions."
#property strict

#include "../../Include/SENTINEL/Tests/FoundationTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase2DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase3DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase4DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase5DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase6DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase7DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase8DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase9DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase10DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase11DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase12DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase13DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase14DemoTest.mqh"
#include "../../Include/SENTINEL/Tests/GoldenPipelineIntegrationTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase15ConfluenceTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase16VisualizationTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase17ICTValidationTest.mqh"
#include "../../Include/SENTINEL/Tests/Phase18DeveloperAppTest.mqh"

int    g_passed = 0;
int    g_failed = 0;
string g_report = "=== SENTINEL framework tests ===\r\n";

void Record(string name, bool passed)
{
   if(passed) g_passed++;
   else       g_failed++;
   g_report += (passed ? "[PASS] " : "[FAIL] ") + name + "\r\n";
}

void OnStart()
{
   Record("Foundation", CFoundationTest::RunTest());
   Record("Phase 2", CPhase2DemoTest::RunDemo());
   Record("Phase 3", CPhase3DemoTest::RunDemo());
   Record("Phase 4", CPhase4DemoTest::RunDemo());
   Record("Phase 5", CPhase5DemoTest::RunDemo());
   Record("Phase 6", CPhase6DemoTest::RunDemo());
   Record("Phase 7", CPhase7DemoTest::RunDemo());
   Record("Phase 8", CPhase8DemoTest::RunDemo());
   Record("Phase 9", CPhase9DemoTest::RunDemo());
   Record("Phase 10", CPhase10DemoTest::RunDemo());
   Record("Phase 11", CPhase11DemoTest::RunDemo());
   Record("Phase 12", CPhase12DemoTest::RunDemo());
   Record("Phase 13", CPhase13DemoTest::RunDemo());
   Record("Phase 14", CPhase14DemoTest::RunDemo());
   Record("Golden pipeline", CGoldenPipelineIntegrationTest::RunSuite());
   Record("Phase 15 confluence", CPhase15ConfluenceTest::RunAllTests());
   Record("Phase 16 visualization", CPhase16VisualizationTest::RunAllTests());
   Record("Phase 17 ICT", CPhase17ICTValidationTest::RunAllTests());
   Record("Phase 18 app", CPhase18DeveloperAppTest::RunAllTests());

   g_report += StringFormat("=== %d passed, %d failed ===\r\n", g_passed, g_failed);
   Print(g_report);
   int file = FileOpen("SentinelFrameworkTests.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(file != INVALID_HANDLE)
   {
      FileWriteString(file, g_report);
      FileClose(file);
   }
}
