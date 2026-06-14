import { colors, spacing, typography, containerMaxWidth } from "../theme";

const GITHUB_URL = "https://github.com/pgebheim/be-agentic";

export function Footer() {
  return (
    <footer
      style={{
        backgroundColor: colors.bgSurface,
        borderTop: `1px solid ${colors.border}`,
        marginTop: "auto",
      }}
    >
      <div
        style={{
          maxWidth: containerMaxWidth,
          margin: "0 auto",
          padding: `${spacing[8]} ${spacing[6]}`,
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          flexWrap: "wrap",
          gap: spacing[4],
        }}
      >
        <span
          style={{
            color: colors.textSubtle,
            fontFamily: typography.fontSans,
            fontSize: typography.size.sm,
          }}
        >
          be-agentic — minimal BFT blockchain built on commonware
        </span>
        <a
          href={GITHUB_URL}
          target="_blank"
          rel="noopener noreferrer"
          style={{
            color: colors.textSubtle,
            textDecoration: "none",
            fontFamily: typography.fontSans,
            fontSize: typography.size.sm,
            transition: "color 0.15s",
          }}
          onMouseEnter={(e) =>
            ((e.currentTarget as HTMLAnchorElement).style.color =
              colors.textMuted)
          }
          onMouseLeave={(e) =>
            ((e.currentTarget as HTMLAnchorElement).style.color =
              colors.textSubtle)
          }
        >
          View on GitHub
        </a>
      </div>
    </footer>
  );
}
