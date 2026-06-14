import { colors, typography, spacing, containerMaxWidth } from "../theme";

const EXPLORER_URL = "http://localhost:5174";
const GITHUB_URL = "https://github.com/pgebheim/be-agentic";

const metrics: { value: string; label: string }[] = [
  { value: "~200ms", label: "Block time" },
  { value: "~300ms", label: "Finality" },
];

export function Hero() {
  return (
    <section
      style={{
        maxWidth: containerMaxWidth,
        margin: "0 auto",
        paddingTop: spacing[20],
        paddingBottom: spacing[20],
        textAlign: "center",
      }}
    >
      {/* Product name */}
      <h1
        style={{
          fontFamily: typography.fontSans,
          fontSize: typography.size["5xl"],
          fontWeight: typography.weight.bold,
          lineHeight: typography.leading.tight,
          letterSpacing: "-0.03em",
          color: colors.text,
          margin: 0,
          marginBottom: spacing[4],
        }}
      >
        be-agentic
      </h1>

      {/* Tagline */}
      <p
        style={{
          fontFamily: typography.fontSans,
          fontSize: typography.size["2xl"],
          fontWeight: typography.weight.normal,
          lineHeight: typography.leading.snug,
          color: colors.textMuted,
          margin: 0,
          marginBottom: spacing[10],
          maxWidth: "600px",
          marginLeft: "auto",
          marginRight: "auto",
        }}
      >
        a wickedly fast BFT blockchain on commonware
      </p>

      {/* CTA buttons */}
      <div
        style={{
          display: "flex",
          flexWrap: "wrap",
          gap: spacing[4],
          justifyContent: "center",
          marginBottom: spacing[16],
        }}
      >
        <a
          href={EXPLORER_URL}
          style={{
            display: "inline-block",
            backgroundColor: colors.brand,
            color: colors.text,
            fontFamily: typography.fontSans,
            fontSize: typography.size.base,
            fontWeight: typography.weight.semibold,
            textDecoration: "none",
            padding: `${spacing[3]} ${spacing[8]}`,
            borderRadius: spacing[2],
            transition: "background-color 0.15s",
          }}
          onMouseEnter={(e) =>
            ((e.currentTarget as HTMLAnchorElement).style.backgroundColor =
              colors.brandDark)
          }
          onMouseLeave={(e) =>
            ((e.currentTarget as HTMLAnchorElement).style.backgroundColor =
              colors.brand)
          }
        >
          View the explorer
        </a>

        <a
          href={GITHUB_URL}
          target="_blank"
          rel="noopener noreferrer"
          style={{
            display: "inline-block",
            backgroundColor: "transparent",
            color: colors.text,
            fontFamily: typography.fontSans,
            fontSize: typography.size.base,
            fontWeight: typography.weight.semibold,
            textDecoration: "none",
            padding: `${spacing[3]} ${spacing[8]}`,
            borderRadius: spacing[2],
            border: `1px solid ${colors.border}`,
            transition: "border-color 0.15s, color 0.15s",
          }}
          onMouseEnter={(e) => {
            const el = e.currentTarget as HTMLAnchorElement;
            el.style.borderColor = colors.brandLight;
            el.style.color = colors.brandLight;
          }}
          onMouseLeave={(e) => {
            const el = e.currentTarget as HTMLAnchorElement;
            el.style.borderColor = colors.border;
            el.style.color = colors.text;
          }}
        >
          GitHub
        </a>
      </div>

      {/* Headline metrics */}
      <div
        style={{
          display: "inline-flex",
          flexWrap: "wrap",
          gap: spacing[12],
          justifyContent: "center",
          backgroundColor: colors.bgSurface,
          border: `1px solid ${colors.border}`,
          borderRadius: spacing[3],
          padding: `${spacing[6]} ${spacing[12]}`,
        }}
      >
        {metrics.map(({ value, label }) => (
          <div
            key={label}
            style={{
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              gap: spacing[1],
            }}
          >
            <span
              style={{
                fontFamily: typography.fontMono,
                fontSize: typography.size["3xl"],
                fontWeight: typography.weight.bold,
                color: colors.brand,
                lineHeight: typography.leading.tight,
              }}
            >
              {value}
            </span>
            <span
              style={{
                fontFamily: typography.fontSans,
                fontSize: typography.size.sm,
                fontWeight: typography.weight.medium,
                color: colors.textMuted,
                textTransform: "uppercase",
                letterSpacing: "0.08em",
              }}
            >
              {label}
            </span>
          </div>
        ))}
      </div>
    </section>
  );
}
