import { useLiveHead } from "../hooks";
import { relativeTime, shortDigest } from "../format";

/**
 * Live chain-head indicator. Reflects the latest finalized block as it
 * advances. The data comes from {@link useLiveHead}, which is backed by the
 * client's finalization stream (fixture polling today, `/ws` later).
 */
export function LiveHeadIndicator() {
  const head = useLiveHead();

  return (
    <div className="live-head" aria-live="polite">
      <span className={`live-dot ${head ? "live" : "pending"}`} aria-hidden />
      {head ? (
        <span>
          Head <strong>#{head.height}</strong>{" "}
          <code>{shortDigest(head.digest)}</code>{" "}
          <span className="muted">{relativeTime(head.timestamp)}</span>
        </span>
      ) : (
        <span className="muted">Connecting…</span>
      )}
    </div>
  );
}
