import { colors, spacing, typography, containerMaxWidth } from "../theme";

const GITHUB_URL = "https://github.com/pgebheim/be-agentic";
const EXPLORER_URL = "http://localhost:5174";

export function Header() {
  return (
    <header
      style={{
        backgroundColor: colors.bgSurface,
        borderBottom: `1px solid ${colors.border}`,
        position: "sticky",
        top: 0,
        zIndex: 100,
      }}
    >
      <div
        style={{
          maxWidth: containerMaxWidth,
          margin: "0 auto",
          padding: `${spacing[4]} ${spacing[6]}`,
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
        }}
      >
        <a
          href="/"
          style={{
            color: colors.text,
            textDecoration: "none",
            fontFamily: typography.fontSans,
            fontSize: typography.size.xl,
            fontWeight: typography.weight.bold,
            letterSpacing: "-0.02em",
          }}
        >
          be-agentic
        </a>

        <nav
          style={{
            display: "flex",
            alignItems: "center",
            gap: spacing[6],
          }}
        >
          <a
            href={EXPLORER_URL}
            style={{
              color: colors.textMuted,
              textDecoration: "none",
              fontFamily: typography.fontSans,
              fontSize: typography.size.sm,
              fontWeight: typography.weight.medium,
              transition: "color 0.15s",
            }}
            onMouseEnter={(e) =>
              ((e.currentTarget as HTMLAnchorElement).style.color = colors.text)
            }
            onMouseLeave={(e) =>
              ((e.currentTarget as HTMLAnchorElement).style.color =
                colors.textMuted)
            }
          >
            Explorer
          </a>
          <a
            href={GITHUB_URL}
            target="_blank"
            rel="noopener noreferrer"
            style={{
              color: colors.textMuted,
              textDecoration: "none",
              fontFamily: typography.fontSans,
              fontSize: typography.size.sm,
              fontWeight: typography.weight.medium,
              transition: "color 0.15s",
            }}
            onMouseEnter={(e) =>
              ((e.currentTarget as HTMLAnchorElement).style.color = colors.text)
            }
            onMouseLeave={(e) =>
              ((e.currentTarget as HTMLAnchorElement).style.color =
                colors.textMuted)
            }
          >
            GitHub
          </a>
        </nav>
      </div>
    </header>
  );
}
