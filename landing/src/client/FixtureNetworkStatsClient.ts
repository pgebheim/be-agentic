import type { NetworkStats } from "./types.ts";
import type { NetworkStatsClient, Unsubscribe } from "./NetworkStatsClient.ts";

/**
 * In-memory {@link NetworkStatsClient} backed by fixture data, so the landing
 * page renders with no running indexer. It advances the block height over time
 * so the live stats widget has something to display.
 *
 * Fixture data lives here and ONLY here — components never see it.
 */

export interface FixtureNetworkStatsOptions {
  /** Starting block height. */
  startHeight?: number;
  /** Validator count — stays constant (validators don't change block-by-block). */
  validators?: number;
  /** How often (ms) the subscription fires a new stats event. */
  intervalMs?: number;
}

export class FixtureNetworkStatsClient implements NetworkStatsClient {
  private height: number;
  private readonly validators: number;
  private readonly intervalMs: number;

  constructor(options: FixtureNetworkStatsOptions = {}) {
    this.height = options.startHeight ?? 1_240_000;
    this.validators = options.validators ?? 4;
    this.intervalMs = options.intervalMs ?? 3000;
  }

  async getLatestStats(): Promise<NetworkStats> {
    return { height: this.height, validators: this.validators };
  }

  /** Synchronously increment the block height by 1 and return the new stats. */
  advance(): NetworkStats {
    this.height += 1;
    return { height: this.height, validators: this.validators };
  }

  subscribe(onStats: (s: NetworkStats) => void): Unsubscribe {
    // Poll: every interval, advance height and emit the new stats.
    // The real client swaps this body for an indexer API call — the signature
    // and contract stay identical.
    const timer = setInterval(() => {
      onStats(this.advance());
    }, this.intervalMs);

    return () => clearInterval(timer);
  }
}
