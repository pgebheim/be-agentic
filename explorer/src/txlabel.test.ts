// Self-contained assertion module (no test-runner dependency): run with
// `node src/txlabel.test.ts`. Exits non-zero on the first failed case.
import { txCountLabel } from "./txlabel.ts";

function assertEqual(actual: string, expected: string): void {
  if (actual !== expected) {
    throw new Error(`expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
  }
}

assertEqual(txCountLabel(0), "0 txs"); // zero is plural
assertEqual(txCountLabel(1), "1 tx"); // one is singular
assertEqual(txCountLabel(2), "2 txs"); // two or more is plural
assertEqual(txCountLabel(42), "42 txs");

console.log("txlabel: all cases passed");
