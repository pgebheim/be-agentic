import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { App } from "./App";
import { IndexerProvider } from "./IndexerContext";
import { FixtureIndexerClient } from "./client";
import "./index.css";

// The single composition root: pick the concrete IndexerClient here. Today
// it's the fixture; wiring the real REST/WS client (F4) is a one-line swap
// at this seam — no component changes.
const client = new FixtureIndexerClient();

const rootElement = document.getElementById("root");
if (!rootElement) {
  throw new Error("Root element #root not found");
}

createRoot(rootElement).render(
  <StrictMode>
    <IndexerProvider value={client}>
      <App />
    </IndexerProvider>
  </StrictMode>,
);
