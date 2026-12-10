---
name: BASICs
description: Local-first Android project explainer framed as an archival public science museum wall placard and specimen ledger.
colors:
  forest-primary: "#2A4638"
  forest-deep: "#1D3328"
  moss-secondary: "#3A5748"
  ink-body: "#1F3229"
  cream-rag: "#F2EBD8"
  placard-paper: "#FAF6EB"
  tint-paper: "#E7DFCB"
  hairline-rule: "#D2C8B0"
  bracket-rule: "#9DA396"
  sage-bg: "#DCE5DC"
  sage-border: "#8BA794"
  warn-bg: "#F6E3C4"
  warn-border: "#C4965C"
  warn-ink: "#753B00"
  plate-white: "#FFFFFF"
typography:
  display:
    fontFamily: "\"Barlow Condensed\", \"Arial Narrow\", sans-serif"
    fontSize: "clamp(2.15rem, 3.25vw, 3.05rem)"
    fontWeight: 700
    lineHeight: 1.06
    letterSpacing: "-0.015em"
  headline:
    fontFamily: "\"Barlow Condensed\", \"Arial Narrow\", sans-serif"
    fontSize: "clamp(1.85rem, 2.8vw, 2.45rem)"
    fontWeight: 700
    lineHeight: 1.1
    letterSpacing: "-0.01em"
  title:
    fontFamily: "\"Barlow Condensed\", \"Arial Narrow\", sans-serif"
    fontSize: "1.45rem"
    fontWeight: 700
    lineHeight: 1.1
    letterSpacing: "0.025em"
  body:
    fontFamily: "\"Atkinson Hyperlegible\", system-ui, -apple-system, sans-serif"
    fontSize: "1.0625rem"
    fontWeight: 400
    lineHeight: 1.58
    letterSpacing: "0em"
  label:
    fontFamily: "\"Atkinson Hyperlegible\", system-ui, -apple-system, sans-serif"
    fontSize: "0.92rem"
    fontWeight: 700
    lineHeight: 1.3
    letterSpacing: "0em"
  mono:
    fontFamily: "ui-monospace, \"Cascadia Mono\", Consolas, monospace"
    fontSize: "0.9em"
    fontWeight: 400
    lineHeight: 1.4
    letterSpacing: "0em"
rounded:
  none: "0px"
  sm: "4px"
  pill: "999px"
spacing:
  sm: "8px"
  md: "16px"
  lg: "24px"
  xl: "36px"
components:
  button-primary:
    backgroundColor: "{colors.forest-primary}"
    textColor: "{colors.cream-rag}"
    rounded: "{rounded.pill}"
    padding: "10px 20px"
  button-primary-hover:
    backgroundColor: "{colors.forest-deep}"
    textColor: "{colors.placard-paper}"
  button-secondary:
    backgroundColor: "{colors.placard-paper}"
    textColor: "{colors.forest-primary}"
    rounded: "{rounded.pill}"
    padding: "10px 20px"
  chip-query:
    backgroundColor: "{colors.placard-paper}"
    textColor: "{colors.forest-primary}"
    rounded: "{rounded.pill}"
    padding: "8px 14px"
  placard-card:
    backgroundColor: "{colors.placard-paper}"
    textColor: "{colors.ink-body}"
    rounded: "{rounded.none}"
    padding: "24px 26px"
---

# Design System: BASICs

## Overview

**Creative North Star: "Science Museum Wall & Specimen Folio"**

The BASICs web documentation treats software architecture like a daylight museum exhibit: crisp forest-green condensed headlines, accessible readable humanist body prose, warm uncoated rag paper, and double-ruled specification ledgers that keep verified phone behavior visibly separated from experimental territory.

Every element resists inflated SaaS marketing tricks. Sections step along calm horizontal dividers rather than floating shadow boxes, tables align numbers with tabular metrics, and external environmental estimates always carry source attributions beside the claims they inform.

**Key Characteristics:**
- Daylight museum paper field (`#F2EBD8` cream rag paired with `#FAF6EB` inset placards and `docs/assets/plates/paper-texture.png`).
- Single primary forest green accent (`#2A4638`) across headers, primary pills, links, and closing band, paired with strict semantic sage (`#DCE5DC`) vs. amber (`#F6E3C4`) verification status tags.
- Flat, shadow-free surfaces where hierarchy comes from scale, 1px archival hairline rules, open-sided specimen corner brackets, and tonal paper shifts.
- Condensed grotesque headings paired with `Atkinson Hyperlegible` body prose capped around `58ch` to keep rendered line widths comfortable.

## Colors

The palette pairs high-legibility botanical forest greens against uncoated cream paper, reserving warm amber exclusively for experimental or caution badges.

### Primary
- **Deep Forest Green** (`#2A4638`): Display headlines, section headings, table headers, primary pill buttons, active chip fills, focus rings, and the closing repository band.
- **Pressed Forest Deep** (`#1D3328`): Hover button fills, footer canvas, inline code text contrast, and verified tag ink.
- **Moss Ink Secondary** (`#3A5748`): Diagram captions, sub-notes, secondary borders, and citation metadata.

### Neutral
- **Uncoated Cream Rag** (`#F2EBD8`): Primary page canvas and light button text (`cream-palette` intentionally waived in `.impeccable/config.json` per project palette pin).
- **Placard Cream Paper** (`#FAF6EB`): Double-ruled schedule placards, diagrams frames, ledger boxes, research tables, and secondary button fills.
- **Recessed Paper Tint** (`#E7DFCB`): Live Web callout background, inline `.code-ref` tags on light backgrounds, and table headers.
- **Body Charcoal Forest** (`#1F3229`): Long-form prose color keeping WCAG AAA-level contrast on cream ground.
- **Archival Hairline Rule** (`#D2C8B0`): Table separators, row dividers, and inner placard outlines.
- **Specimen Bracket Rule** (`#9DA396`): Outer rectangular placard borders, open specimen L-corner brackets, and chip outlines.

### Status Accents
- **Verified Sage Trio** (`#DCE5DC` background / `#8BA794` border / `#1D3328` text): Used only for verified Android 16 emulator checks and automated test suite status pills.
- **Experimental Amber Trio** (`#F6E3C4` background / `#C4965C` border / `#753B00` text): Reserved for experimental ARM64 hardware, untested commercial AI apps, and offline unverified-trivia notices.

### Named Rules
**The Two-Tone Status Rule.** Sage badges belong strictly to observed passing checks (`flutter test`, Android 16 emulator runs). Experimental or physical-device-untested items always receive amber notices so readers never confuse estimates or untested packages with verified results.

## Typography

**Display Font:** `Barlow Condensed` Bold (`700`), fallback `"Arial Narrow", sans-serif` (self-hosted in `docs/assets/fonts/BarlowCondensed-Bold.ttf`).
**Body Font:** `Atkinson Hyperlegible` Regular (`400`) and Bold (`700`), fallback `system-ui, -apple-system, sans-serif` (self-hosted in `docs/assets/fonts/`).
**Code / Data Font:** `ui-monospace, "Cascadia Mono", Consolas, monospace` used exclusively for code symbols, unit queries, package identifiers, and numeric tokens (`font-variant-numeric: tabular-nums` via `.tabular`).

**Character:** Compressed exhibition lettering gives headings crisp signage authority without expanding vertical bloat, while Atkinson Hyperlegible opens distinct glyph counters across study notes and tables.

### Hierarchy
- **Display** (`700`, `clamp(2.15rem, 3.25vw, 3.05rem)`, `line-height: 1.06`): Page hero `h1`, balanced via `text-wrap: balance`.
- **Headline** (`700`, `clamp(1.85rem, 2.8vw, 2.45rem)`, `line-height: 1.1`): Band section headings (`h2`).
- **Title** (`700`, `1.45rem`–`1.5rem`, `line-height: 1.1`–`1.15`): Placard headings (`.placard-title`, `.water-card-title` set uppercase with `letter-spacing: 0.025em`) and panel headings.
- **Body** (`400`, `1.0625rem`, `line-height: 1.58`): Narrative prose with `58ch` (`--measure`) max line width (`text-wrap: pretty`).
- **Label** (`700`, `0.82rem`–`0.98rem`, `line-height: 1.3`): Navigation items, pills, query chips, table headers, and status tags.

### Named Rules
**The Unbroken Hyphen Rule.** Compound project terms (`Data‑Center`, `GPT‑3`) use non-breaking hyphens where appropriate inside tight headlines and stat figures so display titles never strand dangling single tokens across lines.

## Layout

Content spans a `1240px` maximum container with `16px` inline gutter padding and alternating `#F2EBD8` / `#FAF6EB` full-width section bands separated by `1px solid #D2C8B0`. The hero opens with a `1.02fr / 1.08fr` asymmetric split followed by a full-bleed light-paper tier strip connecting four open-bracket step stages (`1 → 2 → 3 → 4`) to the cooling-water research card.

- Breakpoints: `1100px` (collapses the 4-stage strip arrows into 2x2 grid), `960px` (swaps top nav links for 44px `Menu` drawer button and stacks 2-column grids), `780px` (stacks two-column callouts `.live-web-note` and `.disclosure-quote`), `680px` (stacks `.testing-table` rows into labeled key-value blocks and `.schedule-table` rows vertically).

## Elevation & Depth

This system uses zero drop shadows and zero blurred glow halos. Depth comes entirely from contrasting warm rag ground (`#F2EBD8`) against crisp exhibition placard sheets (`#FAF6EB` or `rgba(250, 246, 235, 0.54)`), hairline dividers (`#D2C8B0`), inset double outlines (`outline-offset: -5px` to `-7px`), and dark forest closure (`#2A4638` -> `#1D3328`).

### Named Rules
**The Flat Archival Rule.** Never add `box-shadow` blur rings or floating card lift animations; indicate hover and focus via crisp color inversion, hairline underlines, or high-contrast 2px outlines (`outline-offset: 3px`).

## Shapes

Sharp rectangular geometry (`border-radius: 0px`) defines all archival ledger boxes, double-ruled schedules, tables, disclosure callouts, and mounted diagram plates, contrasted solely against pill-shaped interactive controls (`border-radius: 999px`) and `4px` micro-badges. Step cards replace full rectangular boxes with open-sided `14px` L-shaped corner brackets built strictly from CSS borders.

## Components

Every control obeys a `44px` minimum interactive target height, explicit visible `:focus-visible` outlines, and unambiguous labels without emoji glyphs.

### Primary Button
- **Shape:** Pill (`999px`).
- **Primary:** `#2A4638` background with `#F2EBD8` bold label, `10px 20px` padding, optional 17px stroke arrow icon.
- **Hover / Focus:** Shifts to `#1D3328` fill and `#FAF6EB` ink; crisp 2px focus ring (`3px` offset).

### Secondary & Dark-Band Buttons
- **Secondary:** `#FAF6EB` fill, `#2A4638` label, `1px solid #3A5748` border; shifts to `#E7DFCB` on hover.
- **Dark-Band Cream & Outline (`#repository`):** `#F2EBD8` solid fill with `#1D3328` label, or `#1D3328` fill with `rgba(242, 235, 216, 0.78)` border on `#2A4638` closing background.

### Query Walkthrough Chips
- **Style:** `999px` pill, `44px` min-height, `8px 14px` padding, `#FAF6EB` ground, `1px solid #9DA396`.
- **State:** `aria-pressed="true"` inverts to `#2A4638` fill and `#F2EBD8` text, paired with a smooth `220ms` cubic-bezier reveal inside the hairline-separated lower output panel.

### Specimen Placard & Open-Bracket Step
- **Corner Style:** `0px` square corners.
- **Background:** `#FAF6EB` (`1px solid #9DA396` border + `-7px` inset `1px solid #D2C8B0` outline) for schedules; transparent paper surface framed by `14px` pseudo-element corner borders for the 4 routing stages.

### Navigation
- **Desktop:** Single top hairline bar (`4` centered anchors: `How it works`, `Privacy`, `Testing`, `Research` plus left `BASICs` mark and right primary CTA pill).
- **Mobile (`<= 960px`):** `Menu` toggle pill expands a full-width vertical drawer closing automatically on link click or `Escape` (returning focus to the toggle).

## Do's and Don'ts

### Do:
- **Do** keep every text measure constrained around `48ch–58ch` (`<= 80` rendered characters) using `text-wrap: pretty` on paragraphs and `text-wrap: balance` on headings.
- **Do** pair offline mechanisms with their exact source class names (`BasicsRouter`, `Bm25Retriever`, `SemanticIntentRouter`) and separate observed emulator runs from untested physical ARM64 targets.
- **Do** preserve keyboard focus visibility, `44px` control heights, and `@media (prefers-reduced-motion: reduce)` fallbacks.

### Don't:
- **Don't** add box shadows, nested bordered cards inside interactive panels, hero metric counters claiming unmeasured water saved, or cream pill `.code-ref` tags inside the dark `#2A4638` closing section.
- **Don't** invent placeholder screenshots of physical phones, commercial license claims absent from the repo root, or unverified third-party AI app promises.
- **Don't** add `A · B · C` bullet separators or uppercase eyebrow labels above main section headings.
