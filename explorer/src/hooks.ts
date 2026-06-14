import { useEffect, useState } from "react";
import type { Block, Digest, Height } from "./types";
import { useIndexer } from "./IndexerContext";

/**
 * Subscribe to the live chain head. Loads the latest block once, then keeps
 * it current via {@link IndexerClient.subscribeFinalizations}.
 *
 * Today the underlying client polls the fixture; swapping to the indexer's
 * `/ws` stream is a change inside the client only — this hook is unchanged.
 */
export function useLiveHead(): Block | null {
  const indexer = useIndexer();
  const [head, setHead] = useState<Block | null>(null);

  useEffect(() => {
    let active = true;
    indexer.getLatestBlock().then((block) => {
      if (active) setHead(block);
    });

    const unsubscribe = indexer.subscribeFinalizations((block) => {
      setHead((prev) =>
        prev === null || block.height >= prev.height ? block : prev,
      );
    });

    return () => {
      active = false;
      unsubscribe();
    };
  }, [indexer]);

  return head;
}

/**
 * Maintain the recent block list, newest first. Seeds from the head's height
 * downward and prepends each newly finalized block.
 */
export function useBlockList(limit = 20): Block[] {
  const indexer = useIndexer();
  const [blocks, setBlocks] = useState<Block[]>([]);

  useEffect(() => {
    let active = true;

    async function seed() {
      const head = await indexer.getLatestBlock();
      const heights: Height[] = [];
      for (let h = head.height; h >= 0 && heights.length < limit; h--) {
        heights.push(h);
      }
      const resolved = await Promise.all(
        heights.map((h) => indexer.getBlockByHeight(h)),
      );
      if (active) {
        setBlocks(resolved.filter((b): b is Block => b !== null));
      }
    }
    void seed();

    const unsubscribe = indexer.subscribeFinalizations((block) => {
      setBlocks((prev) => {
        if (prev.some((b) => b.digest === block.digest)) return prev;
        return [block, ...prev].slice(0, limit);
      });
    });

    return () => {
      active = false;
      unsubscribe();
    };
  }, [indexer, limit]);

  return blocks;
}

/** Fetch a single block by digest (for the detail view). */
export function useBlock(digest: Digest | null): Block | null {
  const indexer = useIndexer();
  const [block, setBlock] = useState<Block | null>(null);

  useEffect(() => {
    if (digest === null) {
      setBlock(null);
      return;
    }
    let active = true;
    indexer.getBlockByDigest(digest).then((b) => {
      if (active) setBlock(b);
    });
    return () => {
      active = false;
    };
  }, [indexer, digest]);

  return block;
}
