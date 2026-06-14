import { colors, typography, spacing, containerMaxWidth } from "../theme";

interface FeatureCard {
  title: string;
  blurb: string;
}

const CARDS: FeatureCard[] = [
  {
    title: "Simplex BFT consensus",
    blurb:
      "Powered by commonware-consensus simplex — a streamlined BFT engine with threshold-signed finalization certificates and pluggable leader election.",
  },
  {
    title: "BLS12-381 threshold signatures",
    blurb:
      "Finalization certificates are produced by BLS12-381 MinSig threshold signatures, giving compact proofs of quorum without revealing individual validator keys.",
  },
  {
    title: "Authenticated p2p",
    blurb:
      "Peer communication runs over commonware-p2p's authenticated module — a fixed, authenticated, and encrypted peer set with no unauthenticated connections.",
  },
  {
    title: "Commonware storage",
    blurb:
      "Finalized blocks land in commonware-storage: archive for write-once ordered block KV, journal for append-only logs, and metadata for atomic small-key state.",
  },
];

export function Features() {
  return (
    <section
      style={{
        maxWidth: containerMaxWidth,
        margin: "0 auto",
        paddingTop: spacing[20],
        paddingBottom: spacing[20],
      }}
    >
      {/* Section heading */}
      <h2
        style={{
          fontFamily: typography.fontSans,
          fontSize: typography.size["3xl"],
          fontWeight: typography.weight.bold,
          lineHeight: typography.leading.tight,
          color: colors.text,
          margin: 0,
          marginBottom: spacing[4],
          textAlign: "center",
        }}
      >
        Built on commonware
      </h2>

      <p
        style={{
          fontFamily: typography.fontSans,
          fontSize: typography.size.lg,
          fontWeight: typography.weight.normal,
          lineHeight: typography.leading.relaxed,
          color: colors.textMuted,
          margin: 0,
          marginBottom: spacing[12],
          textAlign: "center",
          maxWidth: "560px",
          marginLeft: "auto",
          marginRight: "auto",
        }}
      >
        Every layer — consensus, crypto, networking, storage — is a
        production-grade commonware primitive.
      </p>

      {/* Responsive 2×2 grid */}
      <div
        style={{
          display: "grid",
          gridTemplateColumns: "repeat(auto-fit, minmax(260px, 1fr))",
          gap: spacing[6],
        }}
      >
        {CARDS.map(({ title, blurb }) => (
          <div
            key={title}
            style={{
              backgroundColor: colors.bgSurface,
              border: `1px solid ${colors.border}`,
              borderRadius: spacing[3],
              padding: spacing[8],
              display: "flex",
              flexDirection: "column",
              gap: spacing[3],
            }}
          >
            <h3
              style={{
                fontFamily: typography.fontSans,
                fontSize: typography.size.lg,
                fontWeight: typography.weight.semibold,
                lineHeight: typography.leading.snug,
                color: colors.brand,
                margin: 0,
              }}
            >
              {title}
            </h3>
            <p
              style={{
                fontFamily: typography.fontSans,
                fontSize: typography.size.base,
                fontWeight: typography.weight.normal,
                lineHeight: typography.leading.relaxed,
                color: colors.textMuted,
                margin: 0,
              }}
            >
              {blurb}
            </p>
          </div>
        ))}
      </div>
    </section>
  );
}
