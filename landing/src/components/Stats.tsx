import { colors, typography, spacing, containerMaxWidth } from "../theme";
import { useNetworkStats } from "../hooks.ts";

interface StatCard {
  label: string;
  value: string;
}

export function Stats() {
  const stats = useNetworkStats();

  const cards: StatCard[] = [
    {
      label: "Block height",
      value: stats !== null ? stats.height.toLocaleString() : "—",
    },
    {
      label: "Validators",
      value: stats !== null ? stats.validators.toLocaleString() : "—",
    },
  ];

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
        Live network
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
        Real-time stats from the running chain.
      </p>

      <div
        style={{
          display: "grid",
          gridTemplateColumns: "repeat(auto-fit, minmax(200px, 1fr))",
          gap: spacing[6],
        }}
      >
        {cards.map(({ label, value }) => (
          <div
            key={label}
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
            <p
              style={{
                fontFamily: typography.fontSans,
                fontSize: typography.size.sm,
                fontWeight: typography.weight.medium,
                lineHeight: typography.leading.normal,
                color: colors.textMuted,
                margin: 0,
                textTransform: "uppercase",
                letterSpacing: "0.05em",
              }}
            >
              {label}
            </p>
            <p
              style={{
                fontFamily: typography.fontMono,
                fontSize: typography.size["2xl"],
                fontWeight: typography.weight.semibold,
                lineHeight: typography.leading.tight,
                color: colors.brand,
                margin: 0,
              }}
            >
              {value}
            </p>
          </div>
        ))}
      </div>
    </section>
  );
}
