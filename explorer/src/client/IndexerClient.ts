import type { Block, Digest, Height } from "../types";

/**
 * The contract the explorer UI depends on. Components consume only this
 * interface, never a concrete implementation, so the fixture client can be
 * swapped for a real REST/WS client (F4) without touching any view.
 *
 * This mirrors the indexer's API surface from specs/prd.md:
 *   - latest finalized block
 *   - block by height
 *   - block by digest
 *   - a `/ws` finalization stream
 */
export interface IndexerClient {
  /** Most recently finalized block (the chain head). */
  getLatestBlock(): Promise<Block>;

  /** Block at a given height, or `null` if not (yet) finalized. */
  getBlockByHeight(height: Height): Promise<Block | null>;

  /** Block with a given digest, or `null` if unknown. */
  getBlockByDigest(digest: Digest): Promise<Block | null>;

  /**
   * Subscribe to the live finalization stream. The callback fires once per
   * newly finalized block. Returns an unsubscribe function.
   *
   * The fixture implementation polls on an interval; the real client will
   * back this with the indexer's `/ws` WebSocket — same signature, so the
   * UI hook that consumes it does not change.
   */
  subscribeFinalizations(onBlock: (block: Block) => void): Unsubscribe;
}

/** Tear down a subscription created by `subscribeFinalizations`. */
export type Unsubscribe = () => void;
