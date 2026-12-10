(function () {
  "use strict";

  // Mobile navigation drawer
  var navToggle = document.getElementById("nav-toggle");
  var mobileDrawer = document.getElementById("mobile-drawer");

  if (navToggle && mobileDrawer) {
    navToggle.addEventListener("click", function () {
      var expanded = navToggle.getAttribute("aria-expanded") === "true";
      navToggle.setAttribute("aria-expanded", String(!expanded));
      mobileDrawer.hidden = expanded;
    });

    var drawerLinks = mobileDrawer.querySelectorAll("a");
    drawerLinks.forEach(function (link) {
      link.addEventListener("click", function () {
        navToggle.setAttribute("aria-expanded", "false");
        mobileDrawer.hidden = true;
      });
    });
  }

  // Verified BasicsRouter & SemanticIntentRouter walkthrough examples
  var samples = {
    math: {
      badgeClass: "tag tag-verified",
      badgeLabel: "Level 1: Fast local rules (< 5 ms target)",
      networkLabel: "Offline — zero neural weights loaded",
      title: "Query: \"25 * 4\" \u2192 Result: 100",
      detail:
        "Evaluated by MathSolver using deterministic expression parsing (+, -, *, /, ^, %, sqrt, abs, and \"% of\"). No neural model or network call is used.",
      source: "Repository truth: lib/domain/engine/math_solver.dart and basics_router.dart"
    },
    units: {
      badgeClass: "tag tag-verified",
      badgeLabel: "Level 1: Deterministic unit conversion (< 5 ms target)",
      networkLabel: "Offline — instant local formula",
      title: "Query: \"15 km to m\" \u2192 15 km = 15000 m",
      detail:
        "Handled by LocalUtilities across explicit supported units (length, mass, volume, time, MB/GB/KB data, and Celsius/Fahrenheit). Checked cleanly on both unit tests and Fake AI Editor.",
      source: "Repository truth: lib/domain/engine/local_utilities.dart"
    },
    study: {
      badgeClass: "tag tag-verified",
      badgeLabel: "Level 2: Offline study-card match",
      networkLabel: "Offline — up to 3 facts returned",
      title: "Query: \"Ohm's law\" \u2192 Ranked card: Ohm's Law and Electric Power",
      detail:
        "Bm25Retriever (k1 = 1.5, b = 0.75) combined with VectorCache (512-dim signed hashed vectors) matches the NCERT Class 10 Science card in OfflineCorpus (30 cards) and extracts key formulas.",
      source: "Repository truth: lib/domain/engine/bm25_retriever.dart and data/repositories/offline_corpus.dart"
    },
    writing: {
      badgeClass: "tag tag-verified",
      badgeLabel: "Level 2: Editable writing guide",
      networkLabel: "Offline — user edits and finishes draft",
      title: "Query: \"Leave application\" \u2192 Opens fill-in outline + coaching tip",
      detail:
        "LocalWritingTemplates opens 1 of 12 editable outlines with editable recipient, reason, and date fields plus a short tip ('State exact dates first and keep details brief') so the user writes the message.",
      source: "Repository truth: lib/domain/engine/writing_templates.dart"
    },
    concept: {
      badgeClass: "tag tag-verified",
      badgeLabel: "Level 3: Pre-installed Qwen3-0.6B INT4",
      networkLabel: "Offline — 331.2 MiB quantized bundle on phone",
      title: "Query: \"Why is the sky blue?\" \u2192 Approved for local chipset inference",
      detail:
        "SemanticIntentRouter classifies conceptual study questions as localSlmSuitable and runs the pre-installed Apache-2.0 Qwen3-0.6B INT4 model via LiteRT-LM on phone GPU/NPU or multi-thread CPU.",
      source: "Repository truth: lib/domain/engine/semantic_intent_router.dart and ChipsetModelCatalog.kt"
    },
    trivia: {
      badgeClass: "tag tag-experimental",
      badgeLabel: "Honesty check: Refuses unverified trivia offline",
      networkLabel: "Offline fallback — does not guess",
      title: "Query: \"When was Ada Lovelace born?\" \u2192 Refusal or Wikipedia via Live Web",
      detail:
        "SemanticIntentRouter flags specific dates, capitals, and biographical facts as verifiableFactual so a tiny offline model does not fabricate numbers. When Live Web is toggled on, Wikipedia REST supplies a verified source.",
      source: "Repository truth: lib/domain/engine/semantic_intent_router.dart"
    },
    weather: {
      badgeClass: "tag tag-experimental",
      badgeLabel: "Optional Live Web (Off by default)",
      networkLabel: "Requires user to enable Live Web",
      title: "Query: \"Weather in Delhi\" \u2192 Keyless Open-Meteo feed + local synthesis",
      detail:
        "Only when the user enables Live Web does LiveWebManager fetch keyless public Open-Meteo data and synthesize it locally (observed at 2.7 tok/s CPU on the Android 16 emulator) with explicit source URLs.",
      source: "Repository truth: android/.../LiveWebManager.kt"
    }
  };

  var queryButtons = document.querySelectorAll("[data-sample]");
  var outBadge = document.getElementById("route-badge");
  var outNetwork = document.getElementById("route-network");
  var outTitle = document.getElementById("route-title");
  var outDetail = document.getElementById("route-detail");
  var outSource = document.getElementById("route-source");

  var routeOutput = document.querySelector(".route-output");

  function renderSample(key) {
    var item = samples[key];
    if (!item || !outBadge || !outNetwork || !outTitle || !outDetail || !outSource) {
      return;
    }
    outBadge.className = item.badgeClass;
    outBadge.textContent = item.badgeLabel;
    outNetwork.textContent = item.networkLabel;
    outTitle.textContent = item.title;
    outDetail.textContent = item.detail;
    outSource.textContent = item.source;

    if (routeOutput) {
      routeOutput.classList.remove("is-revealed");
      void routeOutput.offsetWidth;
      routeOutput.classList.add("is-revealed");
    }

    queryButtons.forEach(function (btn) {
      var active = btn.getAttribute("data-sample") === key;
      btn.setAttribute("aria-pressed", String(active));
    });
  }

  queryButtons.forEach(function (btn) {
    btn.addEventListener("click", function () {
      renderSample(btn.getAttribute("data-sample"));
    });
  });

  // Diagram view toggle between color overview and B&W labelled RSBVP schematic
  var diagramButtons = document.querySelectorAll("[data-diagram]");
  var diagramImg = document.getElementById("approach-diagram-img");
  var diagramCaption = document.getElementById("approach-diagram-caption");

  var diagrams = {
    color: {
      src: "rsbvp/figures/fig_color_how_basics_works.png",
      alt: "Three-tier BASICs routing flowchart showing Step 0 privacy filter branching to Tier 1 instant rules, Tier 2 offline study library math across 30 NCERT and reference cards, and Tier 3 pre-installed Qwen3-0.6B with honesty check.",
      caption: "Routing diagram from project documentation (docs/rsbvp/figures/fig_color_how_basics_works.png): Step 0 filtering in volatile RAM separates instant local rules, 30 offline study cards, and pre-installed\u00a0Qwen3-0.6B."
    },
    bw: {
      src: "rsbvp/figures/fig_bw_labelled_model.png",
      alt: "Black-and-white labelled line diagram of the BASICs model showing direct prompt input and opt-in AI-app helper entering Step 0 clean-text filter, splitting to Tier 1, Tier 2, and Tier 3, and finishing at an answer card with source badges.",
      caption: "Black-and-white labelled schematic (docs/rsbvp/figures/fig_bw_labelled_model.png) prepared for RSBVP booklet requirements."
    }
  };

  if (navToggle && mobileDrawer) {
    document.addEventListener("keydown", function (evt) {
      if (evt.key === "Escape" && !mobileDrawer.hidden) {
        navToggle.setAttribute("aria-expanded", "false");
        mobileDrawer.hidden = true;
        navToggle.focus();
      }
    });
  }

  diagramButtons.forEach(function (btn) {
    btn.addEventListener("click", function () {
      var key = btn.getAttribute("data-diagram");
      var entry = diagrams[key];
      if (!entry || !diagramImg || !diagramCaption) return;
      diagramImg.src = entry.src;
      diagramImg.alt = entry.alt;
      diagramCaption.textContent = entry.caption;
      diagramButtons.forEach(function (other) {
        other.setAttribute("aria-pressed", String(other === btn));
      });
    });
  });
})();
