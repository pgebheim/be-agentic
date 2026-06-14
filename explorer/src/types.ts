// Domain types for the explorer.
//
// These mirror the Rust `Block`/`Transaction` shape from `crates/types`
// (see specs/prd.md and AGENTS.md). They are intentionally hand-maintained
// — we do NOT import from Rust — and must stay consistent with what the
// indexer serves over REST/WS once F4 fixes the API shape.

/** Block height: number of blocks since genesis (Rust `u64`). */
export type Height = number;

/** A digest is a hex-encoded hash (no `0x` prefix), as the indexer emits it. */
export type Digest = string;

/**
 * A single transaction inside a block.
 *
 * Mirrors the Rust `Transaction` shape. The chain has no VM, so a tx is just
 * an opaque, addressed payload for demo purposes.
 */
export interface Transaction {
  /** Hex digest uniquely identifying this transaction. */
  digest: Digest;
  /** Hex-encoded sender public key / address. */
  from: string;
  /** Hex-encoded recipient public key / address. */
  to: string;
  /** Opaque payload value (demo blockchain has no token economics). */
  amount: number;
}

/**
 * A finalized block.
 *
 * Mirrors the Rust `Block` shape: height, parent digest, timestamp, and a
 * payload of transactions. `digest` and `txCount` are derived fields the
 * indexer surfaces for convenience.
 */
export interface Block {
  /** This block's hex digest. */
  digest: Digest;
  /** Height since genesis. */
  height: Height;
  /** Digest of the parent block (`null` only for genesis). */
  parentDigest: Digest | null;
  /** Unix timestamp in milliseconds when the block was finalized. */
  timestamp: number;
  /** Transactions carried by this block. */
  transactions: Transaction[];
}

/** Convenience: number of transactions in a block. */
export function txCount(block: Block): number {
  return block.transactions.length;
}
