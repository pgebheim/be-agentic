import { useState } from "react";
import type { Digest } from "./types";
import { BlockList } from "./components/BlockList";
import { BlockDetail } from "./components/BlockDetail";
import { LiveHeadIndicator } from "./components/LiveHeadIndicator";

/**
 * App shell. A minimal client-side route: when a block digest is selected we
 * show the detail view, otherwise the list. No router dependency needed for
 * a two-view app — local state is the route.
 */
export function App() {
  const [selected, setSelected] = useState<Digest | null>(null);

  return (
    <div className="app">
      <header className="app-header">
        <h1>be-agentic explorer</h1>
        <LiveHeadIndicator />
      </header>

      <main>
        {selected === null ? (
          <BlockList onSelect={setSelected} />
        ) : (
          <BlockDetail digest={selected} onBack={() => setSelected(null)} />
        )}
      </main>

      <footer className="app-footer muted">
        Rendering from a mocked indexer client — swap to REST/WS once F4 lands.
      </footer>
    </div>
  );
}
