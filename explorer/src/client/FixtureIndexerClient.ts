import type { Block, Digest, Height, Transaction } from "../types";
import type { IndexerClient, Unsubscribe } from "./IndexerClient";

/**
 * In-memory {@link IndexerClient} backed by fixture data, so the UI renders
 * with no running indexer. It also synthesizes new blocks over time so the
 * live-head indicator has something to advance.
 *
 * Fixture data lives here and ONLY here — components never see it.
 */

// --- deterministic fixture helpers -----------------------------------------

/** Cheap, deterministic 16-byte-ish hex digest from a seed string. */
function fakeDigest(seed: string): Digest {
  let h = 2166136261 >>> 0;
  for (let i = 0; i < seed.length; i++) {
    h = Math.imul(h ^ seed.charCodeAt(i), 16777619) >>> 0;
  }
  // Expand to a 64-hex-char (32 byte) string by repeating the mixed hash.
  let out = "";
  let x = h;
  while (out.length < 64) {
    x = Math.imul(x ^ (x >>> 15), 2246822519) >>> 0;
    out += x.toString(16).padStart(8, "0");
  }
  return out.slice(0, 64);
}

function fakeTransactions(blockSeed: string, count: number): Transaction[] {
  const txs: Transaction[] = [];
  for (let i = 0; i < count; i++) {
    txs.push({
      digest: fakeDigest(`${blockSeed}:tx:${i}`),
      from: fakeDigest(`${blockSeed}:from:${i}`).slice(0, 64),
      to: fakeDigest(`${blockSeed}:to:${i}`).slice(0, 64),
      amount: ((i + 1) * 37 + blockSeed.length) % 1000,
    });
  }
  return txs;
}

function buildBlock(
  height: Height,
  parentDigest: Digest | null,
  timestamp: number,
): Block {
  const seed = `block:${height}`;
  // Vary tx count by height so the list looks alive.
  const count = (height * 3 + 1) % 6;
  return {
    digest: fakeDigest(seed),
    height,
    parentDigest,
    timestamp,
    transactions: fakeTransactions(seed, count),
  };
}

/** Seed the chain with a handful of blocks ending ~now. */
function seedChain(length: number, blockIntervalMs: number): Block[] {
  const now = Date.now();
  const blocks: Block[] = [];
  let parent: Digest | null = null;
  for (let height = 0; height < length; height++) {
    const ts = now - (length - 1 - height) * blockIntervalMs;
    const block = buildBlock(height, parent, ts);
    blocks.push(block);
    parent = block.digest;
  }
  return blocks;
}

// --- the client ------------------------------------------------------------

export interface FixtureClientOptions {
  /** How many blocks to seed the chain with. */
  seedLength?: number;
  /** Simulated block interval, also the live-poll cadence. */
  blockIntervalMs?: number;
}

export class FixtureIndexerClient implements IndexerClient {
  private readonly blocks: Block[];
  private readonly byDigest = new Map<Digest, Block>();
  private readonly blockIntervalMs: number;

  constructor(options: FixtureClientOptions = {}) {
    const seedLength = options.seedLength ?? 8;
    this.blockIntervalMs = options.blockIntervalMs ?? 3000;
    this.blocks = seedChain(seedLength, this.blockIntervalMs);
    for (const b of this.blocks) this.byDigest.set(b.digest, b);
  }

  async getLatestBlock(): Promise<Block> {
    return this.blocks[this.blocks.length - 1];
  }

  async getBlockByHeight(height: Height): Promise<Block | null> {
    return this.blocks.find((b) => b.height === height) ?? null;
  }

  async getBlockByDigest(digest: Digest): Promise<Block | null> {
    return this.byDigest.get(digest) ?? null;
  }

  subscribeFinalizations(onBlock: (block: Block) => void): Unsubscribe {
    // Poll: every interval, append a fresh finalized block and emit it.
    // The real client swaps this body for a WebSocket on the indexer's
    // `/ws` stream — the signature and contract stay identical.
    const timer = setInterval(() => {
      const head = this.blocks[this.blocks.length - 1];
      const next = buildBlock(head.height + 1, head.digest, Date.now());
      this.blocks.push(next);
      this.byDigest.set(next.digest, next);
      onBlock(next);
    }, this.blockIntervalMs);

    return () => clearInterval(timer);
  }
}
