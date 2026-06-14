import { Header } from "./components/Header";
import { Footer } from "./components/Footer";
import { Hero } from "./components/Hero";
import { colors, spacing } from "./theme";

/**
 * Home page shell. Composes the shared Header + an empty main (hero, features,
 * and stats sections land here as later children) + Footer.
 */
export function App() {
  return (
    <div
      style={{
        minHeight: "100vh",
        display: "flex",
        flexDirection: "column",
        backgroundColor: colors.bg,
        color: colors.text,
      }}
    >
      <Header />

      <main
        style={{
          flex: 1,
          padding: `${spacing[16]} ${spacing[6]}`,
        }}
      >
        <Hero />
        {/* Features and stats sections slot in after Hero */}
      </main>

      <Footer />
    </div>
  );
}
