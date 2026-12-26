// Settings (\numodelplotsetup) and the colour of the tick-label halo.

// A stroke without a colour takes that of the text, as in TikZ.
#let defaults = (
  axis-label-format: "ieee",
  scale-format: "prefix",
  per-mode: "power",
  decimal-separator: "comma",
  grid: "mm-dots",
  ticks: (stroke: 0.2pt, length: 1.5mm, minor: 0, minor-length: 1mm),
  axis: (stroke: 0.4pt, tip: false),
  xcmmax: 12,
  ycmmax: 10,
  equal: false,
  halo: auto,
  halo-color: auto,
  legend-pos: "north east",
)

#let choices = (
  axis-label-format: ("ieee", "iso", "brackets", "qty-only", "unit-only"),
  scale-format: ("prefix", "exponent", "input"),
  per-mode: ("power", "symbol", "fraction"),
  decimal-separator: ("comma", "point"),
  equal: (true, false),
  halo: (auto, true, false),
)

// Any stroke -- red, 1pt, (dash: "dashed") -- completed with another one.
#let complete(s, base) = {
  let (s, base) = (stroke(s), stroke(base))
  let pick(a, b) = if a == auto { b } else { a }
  stroke(
    paint: pick(s.paint, base.paint),
    thickness: pick(s.thickness, base.thickness),
    cap: pick(s.cap, base.cap),
    join: pick(s.join, base.join),
    dash: pick(s.dash, base.dash),
    miter-limit: pick(s.miter-limit, base.miter-limit),
  )
}

// The settings with the keys of a call worked in, or an error that names
// what is allowed.
#let merged(cfg, keys) = {
  let known(what, name, names) = assert(name in names, message: "numodel-plot: unknown "
    + what + " \"" + name + "\"; use " + names.join(", ", last: " or "))
  for (key, value) in keys {
    known("key", key, defaults.keys())
    if key in choices {
      let allowed = choices.at(key)
      assert(value in allowed, message: "numodel-plot: " + key + " cannot be "
        + repr(value) + "; use " + allowed.map(repr).join(", ", last: " or "))
    } else if key in ("xcmmax", "ycmmax") {
      // 12 as well as 12cm.
      if type(value) == length { value = value / 1cm }
      assert(value >= 1, message: "numodel-plot: " + key + " is less than 1 cm")
    } else if key in ("ticks", "axis") {
      // A stroke, or a dictionary with only the parts that change.
      if type(value) != dictionary { value = (stroke: value) }
      for part in value.keys() { known("part of " + key, part, defaults.at(key).keys()) }
      if value.at("stroke", default: none) != none {
        value.stroke = complete(value.stroke, defaults.at(key).stroke)
      }
      value = cfg.at(key) + value
    }
    cfg.at(key) = value
  }
  cfg
}

// A stack, so that settings can hold for one piece of content only.
#let settings = state("numodel-plot:settings", (defaults,))

/// Change the settings from here on, or, with content, only inside it:
///   #numodelplotsetup(xcmmax: 6)
///   #numodelplotsetup(grid: none)[ ... ]
#let numodelplotsetup(..args) = {
  let keys = args.named()
  let body = args.pos()
  if body == () {
    settings.update(stack => stack.slice(0, -1) + (merged(stack.last(), keys),))
  } else {
    settings.update(stack => stack + (merged(stack.last(), keys),))
    body.join()
    settings.update(stack => stack.slice(0, -1))
  }
}

// ----- Halo colour -----

// One colour for a fill, or none when it does not hide what is behind it.
#let solid(fill) = {
  if type(fill) == color { fill } else if type(fill) == gradient { fill.sample(50%) }
}

// Fills of the blocks, boxes and rects around the current position.
#let backgrounds = state("numodel-plot:backgrounds", ())

/// Typst cannot be asked what is behind a plot.  With this show rule at
/// the top of the document, halo-color: auto also sees coloured frames:
///   #show: match-backgrounds
#let match-backgrounds(body) = {
  let register(it) = {
    let fill = solid(it.fill)
    if fill == none { it } else {
      backgrounds.update(stack => stack + (fill,))
      it
      backgrounds.update(stack => stack.slice(0, -1))
    }
  }
  show block: register
  show box: register
  show rect: register
  body
}

/// The halo colour in force here (needs context): halo-color when it is
/// set, else the nearest coloured frame, else the page, else white.
#let numodelhalo(halo-color: auto) = {
  let color = if halo-color != auto { halo-color } else { settings.get().last().halo-color }
  if color != auto { return color }
  let page-fill = solid(page.fill)
  backgrounds.get().at(-1, default: if page-fill == none { white } else { page-fill })
}
