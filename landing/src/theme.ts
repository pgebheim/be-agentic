/**
 * Design tokens — single source of truth for color, typography, and spacing.
 * Hero, features, and stats sections import from here; nothing hard-codes values.
 */

export const colors = {
  // Brand
  brand: "#0ea5e9",
  brandDark: "#0284c7",
  brandLight: "#38bdf8",

  // Neutrals
  bg: "#0f172a",
  bgSurface: "#1e293b",
  bgElevated: "#334155",

  // Text
  text: "#f1f5f9",
  textMuted: "#94a3b8",
  textSubtle: "#64748b",

  // Borders
  border: "#334155",
  borderSubtle: "#1e293b",

  // Semantic
  success: "#22c55e",
  warning: "#f59e0b",
  error: "#ef4444",
} as const;

export const typography = {
  // Font families
  fontSans:
    "'Inter', 'ui-sans-serif', system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif",
  fontMono:
    "'JetBrains Mono', 'ui-monospace', 'SFMono-Regular', 'Menlo', 'Monaco', monospace",

  // Font sizes (rem)
  size: {
    xs: "0.75rem",
    sm: "0.875rem",
    base: "1rem",
    lg: "1.125rem",
    xl: "1.25rem",
    "2xl": "1.5rem",
    "3xl": "1.875rem",
    "4xl": "2.25rem",
    "5xl": "3rem",
  },

  // Font weights
  weight: {
    normal: 400,
    medium: 500,
    semibold: 600,
    bold: 700,
  },

  // Line heights
  leading: {
    tight: 1.25,
    snug: 1.375,
    normal: 1.5,
    relaxed: 1.625,
  },
} as const;

export const spacing = {
  // Base 4-px scale
  0: "0",
  1: "0.25rem",
  2: "0.5rem",
  3: "0.75rem",
  4: "1rem",
  5: "1.25rem",
  6: "1.5rem",
  8: "2rem",
  10: "2.5rem",
  12: "3rem",
  16: "4rem",
  20: "5rem",
  24: "6rem",
  32: "8rem",
} as const;

export const breakpoints = {
  sm: "640px",
  md: "768px",
  lg: "1024px",
  xl: "1280px",
} as const;

// Container max-width for the responsive layout
export const containerMaxWidth = "1200px";
