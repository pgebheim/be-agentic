// Self-contained assertion module (no test-runner dependency): run with
// `node src/client/FixtureNetworkStatsClient.test.ts` from landing/.
// Exits non-zero on the first failed case.
import type { NetworkStats } from "./types.ts";
import { FixtureNetworkStatsClient } from "./FixtureNetworkStatsClient.ts";

function assertEqual<T>(actual: T, expected: T, label: string): void {
  if (actual !== expected) {
    throw new Error(`${label}: expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
  }
}

async function runTests(): Promise<void> {
  // Test 1: Initial state with configured startHeight and validators
  const client1 = new FixtureNetworkStatsClient({
    startHeight: 100,
    validators: 4,
  });

  const initialStats = await client1.getLatestStats();
  assertEqual(initialStats.height, 100, "Test 1a: initial height");
  assertEqual(initialStats.validators, 4, "Test 1b: initial validators");

  // Test 2: advance() increments height by 1 and returns new stats;
  // subsequent getLatestStats() reflects the advanced height
  const advancedStats1 = client1.advance();
  assertEqual(advancedStats1.height, 101, "Test 2a: advanced height after 1 advance");
  assertEqual(advancedStats1.validators, 4, "Test 2b: validators stable after advance");

  const refetchedStats = await client1.getLatestStats();
  assertEqual(refetchedStats.height, 101, "Test 2c: getLatestStats reflects advance");
  assertEqual(refetchedStats.validators, 4, "Test 2d: validators still stable after refetch");

  // Test 3: Validator count is STABLE across several advance() calls
  const client3 = new FixtureNetworkStatsClient({
    startHeight: 50,
    validators: 7,
  });

  // Advance 5 times and verify validators stay at 7
  for (let i = 0; i < 5; i++) {
    const stats = client3.advance();
    assertEqual(stats.validators, 7, `Test 3: validators stable after advance ${i + 1}`);
  }

  // Test 4: Height advances monotonically: advancing N times from startHeight yields startHeight + N
  const client4 = new FixtureNetworkStatsClient({
    startHeight: 200,
    validators: 3,
  });

  const startHeight = 200;
  for (let i = 1; i <= 5; i++) {
    const stats = client4.advance();
    const expectedHeight = startHeight + i;
    assertEqual(stats.height, expectedHeight, `Test 4: monotonic advance iteration ${i}`);
  }

  // Verify state with getLatestStats after multiple advances
  const finalStats = await client4.getLatestStats();
  assertEqual(finalStats.height, 205, "Test 4b: final height after 5 advances");
  assertEqual(finalStats.validators, 3, "Test 4c: validators stable after multiple advances");

  console.log("FixtureNetworkStatsClient: all cases passed");
}

runTests().catch((err) => {
  console.error("Test failed:", err.message);
  process.exit(1);
});
