export type { NetworkStats } from "./types.ts";
export type { NetworkStatsClient, Unsubscribe } from "./NetworkStatsClient.ts";
export { FixtureNetworkStatsClient } from "./FixtureNetworkStatsClient.ts";

// Centralized construction — swap the real indexer URL here and nothing else changes.
import type { NetworkStatsClient } from "./NetworkStatsClient.ts";
import { FixtureNetworkStatsClient } from "./FixtureNetworkStatsClient.ts";
export const statsClient: NetworkStatsClient = new FixtureNetworkStatsClient();
