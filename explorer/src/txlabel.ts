/** Label a transaction count with the correct singular/plural unit:
 * `"0 txs"`, `"1 tx"`, `"2 txs"`. */
export function txCountLabel(n: number): string {
  return `${n} ${n === 1 ? "tx" : "txs"}`;
}
