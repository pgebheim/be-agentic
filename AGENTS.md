# AGENTS.md — be-agentic project conventions

A minimal BFT blockchain + block explorer built on the
[commonware](https://commonware.xyz) library suite. This file is the
stack-specific contract that the `.claude/` agents and skills read. When
this repo is used as a template, **this is the file you edit** — the
skills themselves are stack-agnostic.

## Project commands (the four lines tooling depends on)

- **Build:** `cargo build`
- **Test:** `cargo test`
- **Lint:** `cargo clippy --all-targets -- -D warnings`
- **Format check:** `cargo fmt --all --check`

Run all four green before opening a PR. The review gate runs them too.

## Stack

- **Language:** Rust, edition 2021. Pinned via `rust-toolchain.toml`.
- **Async runtime:** `commonware-runtime` — `tokio::Runner` for binaries,
  `deterministic::Runner` for reproducible tests. Do **not** pull in
  bare `tokio`/`async-std` directly; go through `commonware-runtime`.
- **Consensus:** `commonware-consensus`, the **`simplex`** module
  (`simplex::Engine`, `simplex::Config`, `simplex::elector::Random`).
  ⚠️ The old `threshold_simplex` module was removed in `2026.5.0` — use
  `simplex`. Don't follow older tutorials that reference it.
- **P2P:** `commonware-p2p`, the `authenticated` module (fixed,
  authenticated, encrypted peer set).
- **Cryptography:** `commonware-cryptography` — **Ed25519** for
  peer/validator identity; **BLS12-381 MinSig** for threshold consensus
  signatures.
- **Storage:** `commonware-storage` — `archive` for finalized blocks
  (write-once ordered KV), `journal` for append-only logs, `metadata`
  for small atomic KV.
- **Codec:** `commonware-codec` for all block/transaction serialization.
- **Explorer front-end:** TypeScript + React (Vite). Talks to the
  indexer's REST + WebSocket API. Lives in `explorer/`.

## Dependency pinning

All `commonware-*` crates are pinned to the synchronized CalVer release
`2026.5.0` from crates.io (not git). Declare them once in the workspace
`[workspace.dependencies]` and inherit via `{ workspace = true }` in
member crates.

## Workspace layout

```
crates/
  types/      # shared block/tx types + codec impls (commonware-codec)
  chain/      # the Application: simplex Automaton + Reporter, engine wiring
  validator/  # full-node binary (consensus participant)
  indexer/    # REST + WebSocket API the explorer reads
  util/       # dependency-free display helpers
explorer/      # React/TS web UI
tools/
  dash/        # be-dash: pretty renderer for the dispatch dashboard
```

New blockchain logic goes in `crates/`. The web UI goes in `explorer/`.
Dev tooling (not part of the chain) goes in `tools/`. Don't invent new
top-level dirs without a reason.

## Architecture (the commonware DSMR flow)

`simplex` BFT consensus produces threshold-signed finalization
certificates → `marshal` orders finalized blocks → the application's
`Reporter::report` receives them (at-least-once — **dedupe**) → the
indexer ingests and serves them over REST/WS → the explorer renders them.

Key traits to implement (from `commonware-consensus`):

- **`Automaton`** — `propose` the next payload, `verify` peers' payloads.
- **`Reporter`** — receive ordered finalized blocks; this is the hook the
  indexer feed hangs off of.
- **`Relay`** — broadcast payloads.

Reference implementation to mirror (don't copy blindly — it tracks
`main`, our deps are pinned): `github.com/commonwarexyz/alto`
(`chain/`, `validator/`, `indexer/`, `explorer/`). The minimal consensus
example is `commonwarexyz/monorepo` → `examples/log`, whose CLI shape
(`--me <i>@<port> --participants <list> --bootstrappers <i>@<ip:port>
--storage-dir <path>`) we follow for the local multi-validator network.

## Code conventions

- Strict types. Avoid `unwrap()`/`expect()` outside tests and
  `main()`-level startup; return `Result` and propagate with `?`.
- Match patterns already in the codebase before introducing new ones.
- Minimum change that satisfies the ticket. No speculative config knobs,
  no error handling for cases that can't occur.
- Comments only where the logic is genuinely non-obvious.
- Tests colocate with source (`#[cfg(test)] mod tests`) or in a sibling
  `tests/` dir for integration tests. Use the `deterministic` runtime for
  consensus/timing tests so they're reproducible.
