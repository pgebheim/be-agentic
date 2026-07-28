# PRD — be-agentic: a minimal blockchain + explorer

## Goal

Build a small, real BFT blockchain on the [commonware](https://commonware.xyz)
library suite, plus a block explorer to watch it run. A local network of
validators reaches BFT consensus on a chain of blocks using `simplex`
consensus; finalized blocks flow to an indexer that serves them over
REST + WebSocket; a web explorer renders the live chain. The point is a
working end-to-end DSMR pipeline — consensus → finalized blocks → indexer
→ UI — that we can stand up locally and demo, not a production L1.

This project doubles as the demo vehicle for the portable multi-agent
workflow in `.claude/`: the features below become epics/sprints, and
several get built in parallel by separate agents.

## Non-goals

- Not a production chain: no token economics, no smart-contract VM, no
  staking/slashing, no mempool gossip optimization, no public testnet.
- No custom consensus — we compose `commonware-consensus::simplex`, we
  don't write a consensus algorithm.
- No persistence guarantees beyond what `commonware-storage` gives us;
  the indexer may start in-memory.
- No auth / multi-tenant concerns in the explorer; it's a read-only viewer.

## Users / consumers

- **Validators** — nodes participating in consensus (the `validator`
  binary), run as a local cluster of ≥4.
- **The indexer** — consumes finalized blocks from a node and exposes
  them.
- **The explorer UI** — a human watching blocks finalize in real time.
- **Us** — running the local network to demo the chain and the workflow.

## Success criteria

1. `cargo build` produces a `validator` binary; a local network of 4
   validators reaches consensus and finalizes a growing chain of blocks.
2. Blocks carry real content (height, parent digest, timestamp, a payload
   of transactions) serialized via `commonware-codec`, persisted to
   `commonware-storage::archive`, and survive a node restart.
3. An `indexer` serves: latest finalized block, block-by-height,
   block-by-digest over REST, and a WebSocket stream of finalization
   events. Finalized-block delivery is deduped (`Reporter` is
   at-least-once).
4. The `explorer` web UI connects to the indexer and shows the chain
   head advancing live, with a block list and a block-detail view.
5. A one-command local-network script brings up the cluster + indexer +
   explorer for the demo.

## Features

| # | Feature | Shape | What it delivers |
|---|---------|-------|------------------|
| F1 | **Block & transaction types** | `[sprint]` | `Block`, `Transaction`, digests, and `commonware-codec` `Encode`/`Decode` in `crates/types`. Foundation everything depends on. |
| F2 | **Chain application (consensus core)** | `[epic]` | `crates/chain`: the `Automaton` (propose/verify), `Reporter` (ordered finalized blocks, deduped), and `engine.rs` wiring `simplex::Engine` + p2p + storage. Children interleave (engine wiring depends on a partial Automaton; Reporter depends on the block type flowing through). |
| F3 | **Validator node binary** | `[epic]` | `crates/validator`: CLI (`--me`, `--participants`, `--bootstrappers`, `--storage-dir`), key/identity setup (Ed25519 + BLS12-381 MinSig threshold), storage wiring, and a local multi-validator run script. Interleaves with F2's engine API. |
| F4 | **Indexer (REST + WebSocket)** | `[epic]` | `crates/indexer`: ingests finalized blocks from a node's `Reporter` feed; serves latest/by-height/by-digest over REST and a `/ws` finalization stream. Children interleave (ingest format ↔ serve format ↔ ws stream). |
| F5 | **Explorer web UI** | `[sprint]` | `explorer/`: React/TS app — live chain head, block list, block detail — reading the indexer's REST + WS. Independent once F4's API shape is fixed. |
| F6 | **Local network + demo script** | `[sprint]` | One command to launch 4 validators + indexer + explorer for the demo, plus a short runbook. Independent glue. |

## Suggested build order (milestones)

1. **M0 — Foundation:** F1 (types). Unblocks everything.
2. **M1 — Consensus runs:** F2 (chain) + F3 (validator) — a local network
   finalizes blocks. These two interleave; build F2 first, F3 close behind.
3. **M2 — Observable:** F4 (indexer) exposes the chain.
4. **M3 — Demo-ready:** F5 (explorer) + F6 (network script), buildable in
   parallel once F4's API is fixed.

## Open questions / risks

- **`simplex` API surface in 2026.5.0.** `threshold_simplex` was folded
  into `simplex`; `simplex::Config` carries `scheme`/`elector`/timeouts.
  The architect must confirm the exact `Automaton`/`Reporter`/`Engine`
  signatures against `docs.rs/commonware-consensus@2026.5.0` and the
  `alto` reference before F2's children are sized.
- **Indexer feed mechanism.** How the indexer receives finalized blocks
  from a node (in-process `Reporter` vs the node POSTing to the indexer,
  as `alto` does). Decide in F4 planning; affects F3↔F4 coupling.
- **Threshold key setup.** BLS12-381 MinSig needs a shared polynomial /
  per-validator shares. For a local demo, a deterministic dev-key
  generation step (fixed seed) is acceptable; F3 owns it.
- **MSRV** is unstated upstream; we pin `stable` via `rust-toolchain.toml`.

## How this maps to the workflow

- `[sprint]` features (F1, F5, F6) → `/rig-sprint plan "<feature>"` →
  issues that each land on `main` on their own; F5/F6 can run as parallel
  `/rig-task`s.
- `[epic]` features (F2, F3, F4) → `/rig-epic plan "<feature>"` → a parent +
  interleaving children on an integration branch, then `/rig-epic run` →
  `/rig-epic review` → `/rig-epic finish`.
