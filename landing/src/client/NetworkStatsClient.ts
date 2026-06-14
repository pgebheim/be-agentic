import type { NetworkStats } from "./types.ts";

/**
 * The contract the landing page depends on. Components consume only this
 * interface, never a concrete implementation, so the fixture client can be
 * swapped for a real REST/WS client without touching any view.
 */
export interface NetworkStatsClient {
  /** Most recent network stats (block height + validator count). */
  getLatestStats(): Promise<NetworkStats>;

  /**
   * Subscribe to live stats updates. The callback fires on each new interval.
   * Returns an unsubscribe function.
   *
   * The fixture implementation polls on an interval; the real client will
   * back this with the indexer's API — same signature, so the hook is unchanged.
   */
  subscribe(onStats: (s: NetworkStats) => void): Unsubscribe;
}

/** Tear down a subscription created by {@link NetworkStatsClient.subscribe}. */
export type Unsubscribe = () => void;
