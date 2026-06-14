import type { Digest } from "./types";

/** Abbreviate a digest for compact display: `abcd1234…ef567890`. */
export function shortDigest(digest: Digest, head = 8, tail = 8): string {
  if (digest.length <= head + tail + 1) return digest;
  return `${digest.slice(0, head)}…${digest.slice(-tail)}`;
}

/** Human-friendly relative time, e.g. "5s ago", "2m ago", "just now". */
export function relativeTime(timestampMs: number, now = Date.now()): string {
  const deltaMs = now - timestampMs;
  if (deltaMs < 1000) return "just now";
  const seconds = Math.floor(deltaMs / 1000);
  if (seconds < 60) return `${seconds}s ago`;
  const minutes = Math.floor(seconds / 60);
  if (minutes < 60) return `${minutes}m ago`;
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `${hours}h ago`;
  const days = Math.floor(hours / 24);
  return `${days}d ago`;
}

/** Format a unix-ms timestamp as a readable absolute time. */
export function absoluteTime(timestampMs: number): string {
  return new Date(timestampMs).toLocaleString();
}
