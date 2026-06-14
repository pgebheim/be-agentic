# Review Patterns

The recurring review-finding catalog for this repo. The `reviewer` agent
walks every pattern against each diff; it's the primary review lens and
the backbone of the review gate. Patterns are numbered — cite the number
in findings. This is a living doc: when a class of bug slips through,
add a pattern so the next review catches it.

These start as stack-agnostic patterns plus a few specific to a
commonware/consensus codebase. Prune or extend for your project.

---

## 1. Caller/reference drift after a contract change

The most common real bug. When a diff changes a function signature,
return type, error behavior, or deletes/renames a symbol:

- **Enumerate every caller** of a changed function and verify each one's
  assumptions still hold (argument order, nullability, error vs. panic,
  units). A change that compiles can still be wrong at a caller.
- **Grep the whole tree** for every removed/renamed symbol — not just
  source: build manifests, CI workflows, scripts, config, docs, generated
  bindings. A dangling reference is a P0/P1 depending on blast radius.

## 2. Error handling: swallow, panic, or mis-propagate

- Look for `unwrap()`/`expect()`/`?`-less error drops introduced on paths
  that can actually fail (I/O, network, decode, lock). Outside tests and
  top-level startup, errors should propagate as `Result`, not panic.
- A `match`/`if let` that silently ignores the error arm is a finding
  unless ignoring is provably correct.
- New fallible code with no test for its error path is a P2 at least.

## 3. Concurrency, async, and runtime misuse

- Holding a lock across an `.await`, or across an I/O call — deadlock /
  contention risk.
- Spawning tasks via the wrong runtime. In this repo all async goes
  through `commonware-runtime` (`Spawner`), not bare `tokio::spawn`.
- Shared mutable state without synchronization; assuming task ordering
  that isn't guaranteed.
- Tests that assert on wall-clock timing instead of the `deterministic`
  runtime — flaky by construction.

## 4. Consensus / Byzantine-safety correctness (this repo)

- **`Reporter` delivers finalized blocks at-least-once** — any handler
  must be idempotent / dedupe by height+digest. A handler that assumes
  exactly-once is a P0.
- Don't trust payloads from peers without verification in `Automaton::
  verify`. Validate parent linkage, height monotonicity, signatures.
- Don't introduce nondeterminism (system time, RNG without a seeded
  source, map iteration order) into anything that feeds consensus — every
  honest validator must compute the same result.
- Key types must not be conflated: Ed25519 identity vs. BLS12-381 MinSig
  threshold signatures serve different roles. Mixing them is a finding.

## 5. Storage / persistence correctness (this repo)

- `archive` is write-once ordered KV for finalized blocks — re-writing a
  key or writing before finalization is a bug.
- Check that what's persisted can be re-read on restart (codec round-trip)
  and that partial writes can't corrupt state (use `metadata` atomicity
  where ordering matters).

## 6. Over-engineering / unrequested scope

- A new abstraction, trait, generic parameter, or config knob with exactly
  one caller/one value. Collapse it.
- Code paths added "for flexibility" that nothing exercises — dead on
  arrival. Flag for deletion.
- Defensive checks for states the type system or call graph make
  unreachable.

## 7. Tests that don't test

- A test with no failing assertion, or that would pass against an empty
  implementation.
- Over-mocked tests that assert the mock was called rather than that
  behavior is correct.
- Missing coverage for an acceptance criterion in the ticket.

## 8. Secrets, inputs, and resource hygiene

- Secrets/keys logged, committed, or put in error messages.
- External input (network payloads, CLI args, file contents) used without
  bounds/validation — unbounded allocation, panic on malformed input.
- Resources (file handles, sockets, spawned tasks) created without a
  cleanup path on the error branch.
