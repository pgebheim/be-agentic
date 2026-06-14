import type { Digest } from "../types";
import { useBlock } from "../hooks";
import { absoluteTime, relativeTime, shortDigest } from "../format";

interface BlockDetailProps {
  digest: Digest;
  onBack: () => void;
}

/** Full detail for a single block: all fields plus its transaction list. */
export function BlockDetail({ digest, onBack }: BlockDetailProps) {
  const block = useBlock(digest);

  return (
    <section className="block-detail">
      <button type="button" className="back" onClick={onBack}>
        ← Back to list
      </button>

      {block === null ? (
        <p className="muted">Loading block {shortDigest(digest)}…</p>
      ) : (
        <>
          <h2>Block #{block.height}</h2>
          <dl className="fields">
            <dt>Digest</dt>
            <dd>
              <code>{block.digest}</code>
            </dd>

            <dt>Parent</dt>
            <dd>
              {block.parentDigest ? (
                <code>{block.parentDigest}</code>
              ) : (
                <span className="muted">genesis (no parent)</span>
              )}
            </dd>

            <dt>Height</dt>
            <dd>{block.height}</dd>

            <dt>Timestamp</dt>
            <dd>
              {absoluteTime(block.timestamp)}{" "}
              <span className="muted">({relativeTime(block.timestamp)})</span>
            </dd>

            <dt>Transactions</dt>
            <dd>{block.transactions.length}</dd>
          </dl>

          <h3>Transactions</h3>
          {block.transactions.length === 0 ? (
            <p className="muted">No transactions in this block.</p>
          ) : (
            <table>
              <thead>
                <tr>
                  <th>Digest</th>
                  <th>From</th>
                  <th>To</th>
                  <th>Amount</th>
                </tr>
              </thead>
              <tbody>
                {block.transactions.map((tx) => (
                  <tr key={tx.digest}>
                    <td>
                      <code>{shortDigest(tx.digest)}</code>
                    </td>
                    <td>
                      <code>{shortDigest(tx.from)}</code>
                    </td>
                    <td>
                      <code>{shortDigest(tx.to)}</code>
                    </td>
                    <td>{tx.amount}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </>
      )}
    </section>
  );
}
