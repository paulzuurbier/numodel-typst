// \drawplot: the grid, the axes with their labels, and the plot body.
//
// Inside, positions are in cm from the top left corner of the axes, with
// y downward.  One tick is 1 cm, so tick i is simply at i.

#import "number.typ": pow10, tick-number, to-number
#import "setup.typ": complete, merged, numodelhalo, settings
#import "dims.typ": plot-dims, snap, tick-distance, widen
#import "elements.typ": *

/// A stroke of dots, one every millimetre: the default grid, for use with
/// another colour or size, as in grid: mm-dots(paint: gray).
#let mm-dots(paint: auto, thickness: 0.5pt) = {
  // Dashes with round ends.  Not of length 0: PDFium (Chrome, Edge) makes
  // those 0.1pt long without making the gaps shorter, and the dots drift
  // off the millimetres by 3.5 %.
  let dash = 0.01pt
  stroke(paint: paint, thickness: thickness, cap: "round",
    dash: (array: (dash, 1mm - dash), phase: dash / 2))
}

// Distances in the LaTeX version: `inner sep' of a tick label, half a
// line width of `outer sep', and the shift of a label past its axis.
#let label-pad = 1pt
#let outer-sep = 0.2pt
#let past-axis = 2em

#let halo-width = 1.6pt
#let halo-transparency = 20%

// ----- Text -----

// Labels are placed by what is visible of them, not by the line height.
// That includes the tails of a line, hence less leading than usual.
#let label-text(body, bottom-edge: "bounds") = {
  set text(top-edge: "bounds", bottom-edge: bottom-edge)
  set par(leading: 0.4em, justify: false)
  body
}
// Nodes and the legend can hold running text, which needs its baselines.
#let running-text(body) = {
  set text(top-edge: "cap-height", bottom-edge: "baseline")
  set par(leading: 0.65em, justify: false)
  body
}

// A label with its size and its height above the baseline.
#let measured(body) = (
  body: label-text(body),
  size: measure(label-text(body)),
  ascent: measure(label-text(body, bottom-edge: "baseline")).height,
)

// A piece of text on the canvas: its box (with `pad` around the text) in
// absolute lengths, and whether it gets a halo.
#let item(x, y, body, pad: 0pt, size: auto, halo: false) = {
  let size = if size == auto { measure(body) } else { size }
  (x: x, y: y, w: size.width + 2 * pad, h: size.height + 2 * pad, pad: pad, body: body, halo: halo)
}

// The point is room to spare: a box of exactly the measured width can
// wrap its text through rounding.
#let put(it, body) = place(top + left, dx: it.x + it.pad, dy: it.y + it.pad,
  box(width: it.w - 2 * it.pad + 1pt, align(left, body)))

// The halo follows the outlines of the characters: the text once more, as
// a fat, round, slightly transparent line, underneath the text itself.
#let halo-copy(body, color) = {
  set text(
    fill: color.transparentize(100%),
    stroke: stroke(
      paint: color.transparentize(halo-transparency),
      thickness: halo-width, cap: "round", join: "round",
    ),
  )
  body
}

// ----- Limits -----

#let auto-limits(limits, plots, cfg) = {
  let (xmin, xmax, ymin, ymax) = limits
  let or-extreme(limit, extreme, values) = {
    if limit != auto { return to-number(limit) }
    assert(values != (), message: "numodel-plot: give xmin, xmax, ymin and ymax, "
      + "or a series of points to take them from")
    extreme(..values)
  }
  if xmin == auto or xmax == auto {
    let xs = plots.map(p => {
      if type(p.data) == array { sample(p.data, none, 0).filter(q => q != none).map(q => q.at(0)) }
      else if p.domain != auto { p.domain }
      else { () }
    }).join(default: ())
    xmin = or-extreme(xmin, calc.min, xs)
    xmax = or-extreme(xmax, calc.max, xs)
  }
  if ymin == auto or ymax == auto {
    // A function runs to the end of the axis, so to the rounded limits.
    let (lo, hi) = widen(to-number(xmin), to-number(xmax))
    let x = snap(lo, hi, tick-distance((lo, hi, cfg.xcmmax)))
    let ys = plots.map(p => {
      sample(p.data, if p.domain == auto { (x.min, x.max) } else { p.domain }, p.samples)
        .filter(q => q != none and q.at(0) >= x.min and q.at(0) <= x.max).map(q => q.at(1))
    }).join(default: ())
    ymin = or-extreme(ymin, calc.min, ys)
    ymax = or-extreme(ymax, calc.max, ys)
  }
  (xmin, xmax, ymin, ymax)
}

// ----- Grid, ticks and axis lines -----

// The strokes of the major and the minor grid lines.  A line without
// thickness or colour looks like pgfplots' default grid.
#let grid-strokes(grid, ink) = {
  let line(s) = if s == "mm-dots" { complete(mm-dots(), ink) }
    else if s not in (none, "none") {
      let s = stroke(s)
      complete(s, if s.dash == mm-dots().dash { ink } else { 0.2pt + gray })
    }
  if type(grid) == dictionary and ("major" in grid or "minor" in grid) {
    (line(grid.at("major", default: none)), line(grid.at("minor", default: none)))
  } else { (line(grid), line(grid)) }
}

#let draw-grid(d, axes, strokes, minor, covered) = {
  let (major-stroke, minor-stroke) = strokes
  // A hair longer than the axis.  At exactly the full length it depends
  // on rounding, and so on the PDF viewer, whether the last dot is drawn.
  let extra = 0.001
  let vertical(x, s) = place(top + left, line(start: cm((x, d.ycm)), end: cm((x, -extra)), stroke: s))
  let horizontal(y, s) = place(top + left, line(start: cm((0, y)), end: cm((d.xcm + extra, y)), stroke: s))
  let between(n) = range(n).map(i => range(1, minor + 1).map(k => i + k / (minor + 1))).flatten()
  if minor-stroke != none {
    for x in between(d.xcm) { vertical(x, minor-stroke) }
    for y in between(d.ycm) { horizontal(d.ycm - y, minor-stroke) }
  }
  if major-stroke != none {
    // No dots underneath the axis lines, where they would stick out.
    for x in range(d.xcm + 1) { if not covered or x != axes.y { vertical(x, major-stroke) } }
    for y in range(d.ycm + 1) { if not covered or y != axes.x { horizontal(y, major-stroke) } }
  }
}

#let draw-ticks(d, axes, ticks) = {
  let draw(positions, length) = {
    let half = length / 2cm
    for x in positions(d.xcm) {
      place(top + left, line(start: cm((x, axes.x - half)), end: cm((x, axes.x + half)), stroke: ticks.stroke))
    }
    for y in positions(d.ycm) {
      place(top + left, line(start: cm((axes.y - half, d.ycm - y)), end: cm((axes.y + half, d.ycm - y)), stroke: ticks.stroke))
    }
  }
  if ticks.stroke == none { return }
  let m = ticks.minor
  draw(n => range(n).map(i => range(1, m + 1).map(k => i + k / (m + 1))).flatten(), ticks.minor-length)
  draw(n => range(n + 1), ticks.length)
}

// An axis from a to b, with pgf's standard arrow tip if asked for.
#let draw-axis(a, b, axis) = {
  let width = axis.stroke.thickness
  let with-ends(cap) = complete((cap: cap), axis.stroke)
  // Square ends close the corner between the two axes.
  if not axis.tip {
    return place(top + left, line(start: cm(a), end: cm(b), stroke: with-ends("square")))
  }
  let u = (0.28pt + 0.3 * width) / 1cm
  let (dx, dy) = if a.at(1) == b.at(1) { (1, 0) } else { (0, -1) }
  let at(along, across) = cm((b.at(0) + along * dx - across * dy, b.at(1) + along * dy + across * dx))
  let start = -0.75 * u - 0.4 * width / 1cm
  place(top + left, line(start: cm(a), end: at(start, 0), stroke: with-ends("butt")))
  let half(side) = (
    curve.move(at(start - 3 * u, side * 4 * u)),
    curve.cubic(at(start - 2.75 * u, side * 2.5 * u), at(start, side * 0.25 * u), at(start + 0.75 * u, 0)),
  )
  place(top + left, curve(
    stroke: stroke(paint: axis.stroke.paint, thickness: 0.8 * width, cap: "round", join: "round"),
    ..half(1), ..half(-1),
  ))
}

// ----- Labels -----

// Which labels fit on the x-axis: all, or every 2nd, 5th, ... tick,
// counted from zero.
#let fitting(labels, first, gap) = {
  for step in (1, 2, 5, 10, 20, 50) {
    let kept = labels.enumerate().filter(((i, _)) => calc.rem-euclid(first + i, step) == 0)
    let ok = kept.zip(kept.slice(calc.min(1, kept.len()))).all((((i, a), (j, b))) => {
      (j - i) * 1cm >= (a.size.width + b.size.width) / 2 + gap
    })
    if ok { return kept }
  }
  labels.enumerate()
}

// All texts around the axes, as items.
#let axis-items(d, axes, ticks, cfg, sep) = {
  let em = 1em.to-absolute()
  let (width, height) = (d.xcm * 1cm, d.ycm * 1cm)
  let (axis-x, axis-y) = (axes.y * 1cm, axes.x * 1cm)
  let decimal = (comma: ",", point: ".").at(cfg.decimal-separator)
  let from-axis = ticks.length / 2 + outer-sep + label-pad
  let digit = measured($0$).ascent
  // The LaTeX style gives every tick label a depth of 0.3ex.
  let depth = 0.3 * measure(text(top-edge: "x-height", bottom-edge: "baseline")[x]).height
  let number(i, first, distance, scale) = {
    measured(tick-number((first + i) * distance / pow10(scale), sep: decimal))
  }
  let tick-item(x, baseline, n, halo) = item(x, baseline - n.ascent, n.body, size: n.size, halo: halo)

  // Tick labels.
  let xs = fitting(
    range(d.xcm + 1).map(i => number(i, d.xfirst, d.xtickdistance, d.xscale)),
    d.xfirst, 0.2 * em,
  )
  let ys = range(d.ycm + 1).map(i => number(i, d.yfirst, d.ytickdistance, d.yscale))
  let x-base = if d.xaxis == "top" { axis-y - from-axis - depth } else { axis-y + from-axis + digit }
  let x-edge = if d.xaxis == "top" { x-base - digit - label-pad } else { x-base + depth + label-pad }
  let y-width = calc.max(..ys.map(n => n.size.width))
  let y-side = if d.yaxis == "right" { 1 } else { -1 }
  let y-edge = axis-x + y-side * (from-axis + y-width + label-pad)
  let y-base(i) = height - i * 1cm + (digit - depth) / 2
  // Only an axis through the middle has curves behind its labels.
  let xhalo = if cfg.halo == auto { d.xaxis == "middle" } else { cfg.halo }
  let yhalo = if cfg.halo == auto { d.yaxis == "middle" } else { cfg.halo }
  let items = (
    ..xs.map(((i, n)) => tick-item(i * 1cm - n.size.width / 2, x-base, n, xhalo)),
    ..ys.enumerate().map(((i, n)) => {
      let x = axis-x + y-side * from-axis - if y-side < 0 { n.size.width } else { 0pt }
      tick-item(x, y-base(i), n, yhalo)
    }),
  )

  // Powers of ten that the axis label does not mention.
  // Class "normal": as an operator the dot would get a space after it.
  let power(e) = measured($class("normal", dot.c) 10^#str(e)$)
  let first-quadrant = d.xaxis == "bottom" and d.yaxis == "left"
  let xlabel = if d.xlabel != none { label-text(d.xlabel) }
  let ylabel = if d.ylabel != none { label-text(d.ylabel) }
  let xsize = measure(xlabel)
  let ysize = measure(ylabel)
  let x-end = d.xmax > 0 // the end of the axis away from zero
  let y-end = d.ymax > 0
  let past-x = past-axis.to-absolute() + outer-sep // from the axis to its label
  if d.show-xscale {
    let s = power(d.xscale)
    if first-quadrant {
      // As in pgfplots at 0.9 of the axis, unless the axis label is there.
      let x = calc.max(0.9 * width - s.size.width / 2, (width + xsize.width) / 2 + 0.5 * em)
      items.push(item(x, x-edge + 5pt, s.body, size: s.size))
    } else {
      let (i, last) = if x-end { xs.last() } else { xs.first() }
      let out = last.size.width / 2 + 0.5 * em
      let x = i * 1cm + if x-end { out } else { -out - s.size.width }
      items.push(tick-item(x, x-base, s, xhalo))
      if d.xaxis == "middle" {
        let reach = if x-end { x + s.size.width - width } else { -x }
        past-x = calc.max(past-x, reach + 0.5 * em - sep)
      }
    }
  }
  if d.show-yscale {
    let s = power(d.yscale)
    if first-quadrant {
      items.push(tick-item(sep, -em, s, false))
    } else {
      let x = axis-x + y-side * from-axis - if y-side < 0 { s.size.width } else { 0pt }
      let baseline = if y-end { y-base(d.ycm) - digit - 0.5 * em } else { y-base(0) + s.ascent + 0.5 * em }
      items.push(tick-item(x, baseline, s, yhalo))
    }
  }

  // Axis labels: beside the tick labels, or past the end of an axis
  // through the middle.
  if xlabel != none {
    let (w, h) = (xsize.width + 2 * sep, xsize.height + 2 * sep)
    let (x, y) = if d.xaxis == "bottom" { ((width - w) / 2, x-edge + outer-sep) }
      else if d.xaxis == "top" { ((width - w) / 2, x-edge - outer-sep - h) }
      else { (if x-end { width + past-x } else { -past-x - w }, axis-y - h / 2) }
    items.push(item(x, y, xlabel, pad: sep, size: xsize))
  }
  if ylabel != none {
    let (w, h) = (ysize.width + 2 * sep, ysize.height + 2 * sep)
    let past-y = past-axis.to-absolute() + outer-sep
    let (x, y) = if d.yaxis == "left" { (y-edge - outer-sep - w, (height - h) / 2) }
      else if d.yaxis == "right" { (y-edge + outer-sep, (height - h) / 2) }
      else { (axis-x - w / 2, if y-end { -past-y - h } else { height + past-y }) }
    items.push(item(x, y, ylabel, pad: sep, size: ysize))
  }
  items
}

// ----- Plot body -----

#let legend-places = (
  "north east": (at: (0.98, 0.98), anchor: "north east"),
  "north west": (at: (0.02, 0.98), anchor: "north west"),
  "south east": (at: (0.98, 0.02), anchor: "south east"),
  "south west": (at: (0.02, 0.02), anchor: "south west"),
  "outer north east": (at: (1.03, 1), anchor: "north west"),
)

// The legend as one item, laid out as pgfplots does: 6 mm of line, then
// the text, in rows with 2pt around them.
#let legend-item(entries, d, position, background, ink) = {
  let place-at = if type(position) == dictionary { position } else { legend-places.at(position, default: none) }
  assert(place-at != none, message: "numodel-plot: unknown legend-pos " + repr(position)
    + "; use " + legend-places.keys().map(repr).join(", ") + " or (at: (x, y), anchor: ...)")
  let sample-width = 6mm
  let (frame-x, frame-y, row-pad, gap) = (3pt, 2pt, 2pt, 2.4pt)
  let digit = measure(running-text[0]).height
  let depth = 0.15em.to-absolute()
  let texts = entries.map(e => running-text(e.legend))
  let sizes = texts.map(t => measure(t))
  let heights = sizes.map(s => calc.max(s.height, digit))

  let x = frame-x + row-pad // of the line; the text comes after it
  let text-x = x + sample-width + gap
  let width = text-x + calc.max(..sizes.map(s => s.width)) + row-pad + frame-x
  let height = heights.map(h => h + depth + 2 * row-pad).sum() + 2 * frame-y

  let body = box(width: width, height: height, fill: background, stroke: 0.4pt + ink, {
    let y = frame-y
    for (e, body, size, h) in entries.zip(texts, sizes, heights) {
      let baseline = y + row-pad + h
      let middle = baseline - digit / 2
      if e.kind == "fill" {
        place(top + left, dx: x, dy: middle - 1mm, rect(width: sample-width, height: 2mm, fill: e.fill, stroke: none))
      } else {
        if e.line != none { place(top + left, dx: x, dy: middle, line(length: sample-width, stroke: e.line)) }
        if e.mark != none {
          let mark = mark-curve(((0, 0),), e.mark, e.legend-mark-size, e.paint, e.mark-line)
          place(top + left, dx: x + sample-width / 2, dy: middle, mark)
        }
      }
      place(top + left, dx: text-x, dy: baseline - size.height, box(width: size.width + 1pt, align(left, body)))
      y = baseline + depth + row-pad
    }
  })
  let (fx, fy) = place-at.at
  let (ax, ay) = anchor-fraction(place-at.anchor)
  let size = (width: width, height: height)
  item(fx * d.xcm * 1cm - ax * width, (1 - fy) * d.ycm * 1cm - ay * height, body, size: size)
}

// The curves, marks and areas; `at` maps axis coordinates to cm.
#let draw-plot(p, d, at) = {
  let (width, height) = (d.xcm, d.ycm)
  let points = sample(p.data, if p.domain == auto { (d.xmin, d.xmax) } else { p.domain }, p.samples)
    .map(q => if q != none { at(q) })
  if p.line != none {
    // Clipped at half a line width outside the axes, so that a line along
    // the edge keeps its full width.
    let margin = p.line.thickness / 2
    let runs = if p.smooth { points.split(none).filter(run => run.len() > 1) }
      else { clip-runs(points, -1, -1, width + 1, height + 1) }
    let parts = runs.map(if p.smooth { smooth-parts } else { line-parts }).flatten()
    if parts != () {
      place(top + left, dx: -margin, dy: -margin, box(
        width: width * 1cm + 2 * margin, height: height * 1cm + 2 * margin, clip: true,
        place(top + left, dx: margin, dy: margin, curve(stroke: p.line, ..parts)),
      ))
    }
  }
  if p.mark != none {
    // As in pgfplots, a mark is drawn completely or not at all.
    let e = 1e-6
    let inside = points.filter(q => q != none).enumerate()
      .filter(((i, (x, y))) => {
        calc.rem(i, p.mark-repeat) == 0 and x > -e and x < width + e and y > -e and y < height + e
      }).map(q => q.last())
    if inside != () {
      place(top + left, mark-curve(inside, p.mark, p.mark-size, p.paint, p.mark-line))
    }
  }
}

#let draw-fill(f, d, at, named) = {
  let boundary(b) = {
    let (data, domain, samples) = if type(b) == str {
      assert(b in named, message: "numodel-plot: there is no addplot with name " + repr(b))
      let p = named.at(b)
      (p.data, p.domain, p.samples)
    } else { (b, auto, 200) }
    sample(data, if domain == auto { (d.xmin, d.xmax) } else { domain }, samples)
  }
  let (a, b) = f.between.map(boundary)
  // From where both boundaries begin to where the first of them ends.
  let ends(points) = {
    let xs = points.filter(p => p != none).map(p => p.at(0))
    (calc.min(..xs), calc.max(..xs))
  }
  let ((a0, a1), (b0, b1)) = (ends(a), ends(b))
  let (lo, hi) = (calc.max(a0, b0), calc.min(a1, b1))
  if f.domain != auto { (lo, hi) = (calc.max(lo, f.domain.at(0)), calc.min(hi, f.domain.at(1))) }
  let outline = restrict(a, lo, hi) + restrict(b, lo, hi).rev()
  if outline.len() > 2 {
    let limit = 100 * d.ycm // near a pole; far outside the clipped area
    let outline = outline.map(at).map(((x, y)) => (x, calc.clamp(y, -limit, limit)))
    place(top + left, box(width: d.xcm * 1cm, height: d.ycm * 1cm, clip: true,
      place(top + left, curve(fill: f.fill, stroke: none, ..line-parts(outline), curve.close()))))
  }
}

/// A plot on a grid of whole centimetres.
///
/// Limits left at auto follow from the points in the body.  A label is
/// built from a quantity and a unit (xlabelqty: $v$, xlabelunit: "m/s"),
/// or taken as it is (xlabel: [time]).  The other named arguments are
/// keys of numodelplotsetup, for this plot only; the positional ones are
/// the body: addplot, addlegendentry, fillbetween, addnode, addoverlay.
#let drawplot(
  xmin: auto, xmax: auto, ymin: auto, ymax: auto,
  xlabelqty: none, xlabelunit: none, xlabel: auto,
  ylabelqty: none, ylabelunit: none, ylabel: auto,
  ..args,
) = context {
  let cfg = merged(settings.get().last(), args.named())
  let background = numodelhalo(halo-color: cfg.halo-color)
  let ink = text.fill
  let (ticks, axis) = (cfg.ticks, cfg.axis).map(style => {
    if style.stroke != none { style.stroke = complete(style.stroke, ink) }
    style
  })

  let elements = ()
  for e in args.pos().flatten() {
    assert(type(e) == dictionary and "kind" in e, message: "numodel-plot: the body of drawplot consists of "
      + "addplot, addlegendentry, fillbetween, addnode and addoverlay, not " + repr(e))
    if e.kind == "legend" {
      assert(elements != () and "legend" in elements.last(), message: "numodel-plot: addlegendentry goes after an addplot or fillbetween")
      elements.last().legend = e.body
    } else {
      if e.kind == "plot" {
        // The marks and the line have the same colour, unless both are given.
        let own = if e.line != none { e.line.paint } else { auto }
        e.paint = if e.color != auto { e.color } else if own != auto { own } else { ink }
        if e.line != none { e.line = complete(e.line, e.paint) }
      }
      elements.push(e)
    }
  }
  let of-kind(kind) = elements.filter(e => e.kind == kind)
  let plots = of-kind("plot")

  let d = plot-dims(
    auto-limits((xmin, xmax, ymin, ymax), plots, cfg),
    (
      xlabelqty: xlabelqty, xlabelunit: xlabelunit, xlabel: xlabel,
      ylabelqty: ylabelqty, ylabelunit: ylabelunit, ylabel: ylabel,
    ),
    cfg,
  )
  let (width, height) = (d.xcm * 1cm, d.ycm * 1cm)
  let at((x, y)) = ((x - d.xmin) / d.xtickdistance, (d.ymax - y) / d.ytickdistance)
  // The height at which the x-axis runs, and the place of the y-axis.
  let axes = (
    x: (bottom: d.ycm, middle: d.ycm + d.yfirst, top: 0).at(d.xaxis),
    y: (left: 0, middle: -d.xfirst, right: d.xcm).at(d.yaxis),
  )

  // Text: labels, nodes, legend.
  let sep = (1em / 3).to-absolute() // TikZ's inner sep
  let sep-of(length) = length.to-absolute()
  let nodes = of-kind("node").map(n => {
    let body = running-text(n.body)
    let (pad, size) = (sep-of(n.sep), measure(body))
    let (x, y) = at(n.at.map(to-number))
    let (ax, ay) = anchor-fraction(n.anchor)
    item(
      x * 1cm - ax * (size.width + 2 * pad), y * 1cm - ay * (size.height + 2 * pad),
      body, pad: pad, size: size, halo: n.halo,
    )
  })
  let texts = axis-items(d, axes, ticks, cfg, sep) + nodes
  let entries = elements.filter(e => e.at("legend", default: none) != none)
  let legend = if entries != () { (legend-item(entries, d, cfg.legend-pos, background, ink),) } else { () }

  // The picture is as large as the axes with everything around them.
  let all = texts + legend
  let x0 = calc.min(0pt, ..all.map(i => i.x))
  let y0 = calc.min(0pt, ..all.map(i => i.y))
  let x1 = calc.max(width, ..all.map(i => i.x + i.w))
  let y1 = calc.max(height, ..all.map(i => i.y + i.h))

  box(width: x1 - x0, height: y1 - y0, place(top + left, dx: -x0, dy: -y0, {
    // Areas go underneath the grid: the millimetre dots stay countable.
    for f in of-kind("fill") {
      draw-fill(f, d, at, plots.filter(p => p.name != none).map(p => (p.name, p)).to-dict())
    }
    draw-grid(d, axes, grid-strokes(cfg.grid, ink), ticks.minor, axis.stroke != none)
    draw-ticks(d, axes, ticks)
    if axis.stroke != none {
      draw-axis((0, axes.x), (d.xcm, axes.x), axis)
      draw-axis((axes.y, d.ycm), (axes.y, 0), axis)
    }
    for p in plots { draw-plot(p, d, at) }
    // All halos before all texts: no halo covers a neighbouring label.
    for t in texts { if t.halo { put(t, halo-copy(t.body, background)) } }
    for t in texts { put(t, t.body) }
    let point(x, y) = cm(at((x, y)))
    for o in of-kind("overlay") { place(top + left, (o.draw)(d + (point: point))) }
    for l in legend { put(l, l.body) }
  }))
}
