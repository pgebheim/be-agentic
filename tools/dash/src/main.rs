//! be-dash — pretty renderer for the dispatch dashboard.
//!
//! Reads the JSON emitted by `.claude/scripts/inspect.sh --json` on stdin and
//! prints one styled frame (bordered table + colored board chips). The refresh
//! loop lives in `inspect.sh --watch`, which pipes fresh JSON in each tick.

use std::collections::HashMap;
use std::fmt::Write as _;
use std::io::{Read, Write as _};

use comfy_table::presets::UTF8_FULL;
use comfy_table::{Cell, Color, ContentArrangement, Table};
use owo_colors::{AnsiColors, OwoColorize};
use serde::Deserialize;

#[derive(Deserialize, Default)]
struct Data {
    #[serde(default)]
    running: Vec<Run>,
    #[serde(default)]
    board: HashMap<String, i64>,
    #[serde(default)]
    todo: Vec<String>,
    #[serde(default)]
    error: Option<String>,
}

#[derive(Deserialize)]
struct Run {
    n: u64,
    #[serde(default)]
    title: String,
    #[serde(default)]
    status: String,
    #[serde(default)]
    up: String,
    #[serde(default)]
    added: i64,
    #[serde(default)]
    removed: i64,
    #[serde(default)]
    files: i64,
    #[serde(default)]
    pr: String,
    #[serde(default)]
    activity: String,
}

fn status_color(s: &str) -> Color {
    match s {
        "In Progress" => Color::Yellow,
        "In Review" => Color::Cyan,
        "Done" => Color::Green,
        "Todo" => Color::Blue,
        "Backlog" => Color::Grey,
        _ => Color::White,
    }
}

fn status_ansi(s: &str) -> AnsiColors {
    match s {
        "In Progress" => AnsiColors::Yellow,
        "In Review" => AnsiColors::Cyan,
        "Done" => AnsiColors::Green,
        "Todo" => AnsiColors::Blue,
        _ => AnsiColors::Default,
    }
}

fn trunc(s: &str, n: usize) -> String {
    if s.chars().count() <= n {
        s.to_string()
    } else {
        let head: String = s.chars().take(n.saturating_sub(1)).collect();
        format!("{head}…")
    }
}

fn main() {
    let mut input = String::new();
    let _ = std::io::stdin().read_to_string(&mut input);
    let data: Data = serde_json::from_str(&input).unwrap_or_default();

    // Build the whole frame into a buffer first, then emit it in an
    // in-place-friendly way (see the bottom of main).
    let mut out = String::new();
    let _ = writeln!(
        out,
        "{}",
        "⬢ be-agentic · dispatch dashboard".bold().bright_magenta()
    );
    let _ = writeln!(out);

    if let Some(err) = &data.error {
        let _ = writeln!(out, "  {}", format!("⚠ {err}").bold().yellow());
        let _ = writeln!(
            out,
            "  {}",
            "(local view of running implementers still below)".dimmed()
        );
        let _ = writeln!(out);
    }

    if data.running.is_empty() {
        let _ = writeln!(out, "  {}", "no implementers running".dimmed());
    } else {
        let mut table = Table::new();
        table
            .load_preset(UTF8_FULL)
            .set_content_arrangement(ContentArrangement::Dynamic)
            .set_header(vec!["#", "Ticket", "Status", "Up", "Δ", "PR", "Activity"]);
        for r in &data.running {
            let delta = format!("+{} -{} ({}f)", r.added, r.removed, r.files);
            table.add_row(vec![
                Cell::new(format!("#{}", r.n)),
                Cell::new(trunc(&r.title, 26)),
                Cell::new(&r.status).fg(status_color(&r.status)),
                Cell::new(&r.up),
                Cell::new(delta),
                Cell::new(&r.pr),
                Cell::new(trunc(&r.activity, 44)),
            ]);
        }
        let _ = writeln!(out, "{table}");
    }

    let _ = writeln!(out);
    let order = ["Backlog", "Todo", "In Progress", "In Review", "Done"];
    let chips: Vec<String> = order
        .iter()
        .filter_map(|k| {
            data.board.get(*k).map(|v| {
                let chip = format!("{k} {v}");
                chip.color(status_ansi(k)).to_string()
            })
        })
        .collect();
    if !chips.is_empty() {
        let _ = writeln!(out, "  {} {}", "board:".bold(), chips.join("  ·  "));
    }
    let todo = if data.todo.is_empty() {
        "(empty)".dimmed().to_string()
    } else {
        data.todo.join(" ")
    };
    let _ = writeln!(out, "  {} {}", "todo: ".bold(), todo);
    let _ = writeln!(out);
    let _ = writeln!(out, "  {}", "ctrl-c to quit · refreshing".dimmed());

    // In-place-friendly emit: each line erases to end-of-line (\x1b[K) so a
    // shrinking value can't leave stale characters, and the whole frame
    // erases everything below it (\x1b[J). Paired with the cursor-home
    // repaint in `inspect.sh --watch`, the screen updates live with no flash.
    let mut frame = String::new();
    for line in out.lines() {
        frame.push_str(line);
        frame.push_str("\x1b[K\n");
    }
    frame.push_str("\x1b[J");
    print!("{frame}");
    let _ = std::io::stdout().flush();
}
