import { createContext, useContext } from "react";
import type { IndexerClient } from "./client";

/**
 * React context carrying the {@link IndexerClient}. The app provides one
 * concrete client at the root (the fixture today, a REST/WS client later);
 * components read it through {@link useIndexer} and never know which.
 */
const IndexerContext = createContext<IndexerClient | null>(null);

export const IndexerProvider = IndexerContext.Provider;

export function useIndexer(): IndexerClient {
  const client = useContext(IndexerContext);
  if (!client) {
    throw new Error("useIndexer must be used within an <IndexerProvider>");
  }
  return client;
}
