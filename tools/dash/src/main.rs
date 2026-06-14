//! be-dash — pretty renderer for the dispatch dashboard.
//!
//! Reads the JSON emitted by `.claude/scripts/inspect.sh --json` on stdin and
//! prints one styled frame (bordered table + colored board chips). The refresh
//! loop lives in `inspect.sh --watch`, which pipes fresh JSON in each tick.

use std::collections::HashMap;
use std::io::Read;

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
    let mut buf = String::new();
    let _ = std::io::stdin().read_to_string(&mut buf);
    let data: Data = serde_json::from_str(&buf).unwrap_or_default();

    println!(
        "{}",
        "⬢ be-agentic · dispatch dashboard".bold().bright_magenta()
    );
    println!();

    if let Some(err) = &data.error {
        println!("  {}", format!("⚠ {err}").bold().yellow());
        println!(
            "  {}",
            "(local view of running implementers still below)".dimmed()
        );
        println!();
    }

    if data.running.is_empty() {
        println!("  {}", "no implementers running".dimmed());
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
        println!("{table}");
    }

    println!();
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
        println!("  {} {}", "board:".bold(), chips.join("  ·  "));
    }
    let todo = if data.todo.is_empty() {
        "(empty)".dimmed().to_string()
    } else {
        data.todo.join(" ")
    };
    println!("  {} {}", "todo: ".bold(), todo);
    println!();
    println!("  {}", "ctrl-c to quit · refreshing".dimmed());
}
