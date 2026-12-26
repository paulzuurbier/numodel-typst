// Settings (\numodelsetup).

#import "../../numodel-plot/src/setup.typ" as plot
#import "words.typ": syntax-names, words-of
#import "expr.typ": fail

#let defaults = (
  syntax: auto, // auto follows text.lang
  decimal-separator: auto, // auto follows the syntax
  start-format: "rounded",
  units: true,
  blanks: "open",
  blank-mark: auto,
  table-style: (:),
  diagram-style: "tight",
  flowarrow-style: auto,
  valve-style: auto,
  flowarrow-cloud-tip: auto,
  graphscalex: 2,
  graphscaley: 2,
  gridmaxx: 0,
  plot-points: 1000,
)
#let choices = (
  decimal-separator: (auto, "comma", "point"),
  start-format: ("rounded", "input"),
  units: (true, false),
  blanks: ("open", "filled"),
  diagram-style: ("tight", "forrester", "edu"),
  flowarrow-style: (auto, "filled", "hollow"),
  valve-style: (auto, "edu", "circle", "valve"),
  flowarrow-cloud-tip: (auto, true, false),
)
// Set for one model, since they change what it computes or means.
#let model-keys = ("angles", "maxiter", "method", "seed")

#let one-of(list) = list.map(x => if type(x) == str { "\"" + x + "\"" } else { repr(x) }).join(", ", last: " or ")

#let check(key, value) = {
  if key in choices {
    if value not in choices.at(key) { fail(key, " cannot be ", repr(value), "; use ", one-of(choices.at(key))) }
  } else if key == "syntax" {
    if type(value) not in (dictionary, type(auto)) and (type(value) != str or lower(value) not in syntax-names) {
      fail("there is no syntax ", repr(value), "; use ", one-of(("EN", "NL", "FPEVAL")), ", or a dictionary with its words")
    }
  } else if key == "table-style" {
    if type(value) != dictionary { fail("table-style takes arguments of table, such as (inset: 4pt)") }
  } else if key in ("graphscalex", "graphscaley") {
    // 2 as well as 2cm.
    if type(value) == length { value = value / 1cm }
    if value <= 0 { fail(key, " must be more than 0") }
  } else if key in ("gridmaxx", "plot-points") {
    if type(value) != int or value < 0 { fail(key, " is a whole number, 0 for no limit") }
  }
  value
}

#let merged(cfg, keys) = {
  for (key, value) in keys {
    if key not in defaults {
      fail(
        "unknown setting \"", key, "\"; use ", one-of(defaults.keys()),
        ..if key in model-keys { ("\n  ", key, " belongs to one model: newmodel(\"...\", ", key, ": ..., ...)") },
      )
    }
    cfg.at(key) = check(key, value)
  }
  cfg
}

// A stack, so that settings can hold for one piece of content only.
#let settings = state("numodel:settings", (defaults,))

/// Change the settings from here on, or, with content, only inside it:
///   #numodelsetup(syntax: "NL", blanks: "filled")
///   #numodelsetup(units: false)[ ... ]
/// Settings of numodel-plot, such as xcmmax and grid, can be given too.
#let numodelsetup(..args) = {
  let (own, for-plot) = ((:), (:))
  for (key, value) in args.named() {
    if key in plot.defaults and key not in defaults { for-plot.insert(key, value) } else { own.insert(key, value) }
  }
  let body = args.pos()
  // Look at the values here, so that an error points at this call.
  let _ = merged(defaults, own)
  if body == () {
    settings.update(stack => stack.slice(0, -1) + (merged(stack.last(), own),))
    if for-plot != (:) { plot.numodelplotsetup(..for-plot) }
  } else {
    settings.update(stack => stack + (merged(stack.last(), own),))
    if for-plot != (:) { plot.numodelplotsetup(..for-plot, body.join()) } else { body.join() }
    settings.update(stack => stack.slice(0, -1))
  }
}

// The settings in force here, with the keys of one call worked in and the
// words and the decimal mark looked up (needs context).  How a unit is
// printed, per-mode, is a setting of numodel-plot.
#let current(keys) = {
  let (per-mode, ..keys) = (per-mode: plot.settings.get().last().per-mode) + keys
  let cfg = merged(settings.get().last(), keys)
  let words = words-of(cfg.syntax)
  let mark = if cfg.decimal-separator == auto { words.decimal-separator } else { cfg.decimal-separator }
  cfg + (
    words: words,
    decimal-separator: mark,
    sep: (comma: ",", point: ".").at(mark),
    per-mode: plot.merged(plot.defaults, (per-mode: per-mode)).per-mode,
    blank-mark: if cfg.blank-mark == auto { $dots.c$.body } else { cfg.blank-mark },
  )
}
