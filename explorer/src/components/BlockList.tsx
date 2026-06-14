import type { Block, Digest } from "../types";
import { txCount } from "../types";
import { useBlockList } from "../hooks";
import { relativeTime, shortDigest } from "../format";

interface BlockListProps {
  /** Called when a row is selected, with that block's digest. */
  onSelect: (digest: Digest) => void;
}

/** Table of recent blocks: height, short digest, tx count, relative time. */
export function BlockList({ onSelect }: BlockListProps) {
  const blocks = useBlockList();

  return (
    <section className="block-list">
      <h2>Recent blocks</h2>
      <table>
        <thead>
          <tr>
            <th>Height</th>
            <th>Digest</th>
            <th>Txs</th>
            <th>Age</th>
          </tr>
        </thead>
        <tbody>
          {blocks.length === 0 ? (
            <tr>
              <td colSpan={4} className="muted">
                Loading blocks…
              </td>
            </tr>
          ) : (
            blocks.map((block) => (
              <BlockRow key={block.digest} block={block} onSelect={onSelect} />
            ))
          )}
        </tbody>
      </table>
    </section>
  );
}

function BlockRow({
  block,
  onSelect,
}: {
  block: Block;
  onSelect: (digest: Digest) => void;
}) {
  return (
    <tr className="block-row" onClick={() => onSelect(block.digest)}>
      <td>
        <strong>#{block.height}</strong>
      </td>
      <td>
        <code>{shortDigest(block.digest)}</code>
      </td>
      <td>{txCount(block)}</td>
      <td className="muted">{relativeTime(block.timestamp)}</td>
    </tr>
  );
}
