import { useEffect, useState } from "react";
import type { NetworkStats } from "./client/index.ts";
import { statsClient } from "./client/index.ts";

/**
 * Subscribe to live network stats. Loads current stats once on mount, then
 * keeps them current via {@link NetworkStatsClient.subscribe}.
 *
 * Today the underlying client polls the fixture; swapping to a real indexer
 * is a change inside the client only — this hook is unchanged.
 */
export function useNetworkStats(): NetworkStats | null {
  const [stats, setStats] = useState<NetworkStats | null>(null);

  useEffect(() => {
    let active = true;
    statsClient
      .getLatestStats()
      .then((s) => {
        if (active) setStats(s);
      })
      .catch(() => {
        // A real indexer client can reject (network/5xx); keep the widget in
        // its null placeholder state rather than surfacing an unhandled
        // rejection. The fixture never rejects, so this is latent today.
      });

    const unsubscribe = statsClient.subscribe((s) => {
      if (active) setStats(s);
    });

    return () => {
      active = false;
      unsubscribe();
    };
  }, []);

  return stats;
}
