// What goes into \drawplot: curves, points, areas, text -- and the
// geometry to draw them.
//
// Every element is a one-element array, so that a plot body can be a list
// of arguments as well as a code block with one element per line.

#import "number.typ": to-number
#import "setup.typ": complete

/// A curve or a series of points.  The data is one of
///   x => 2 * x                    a function of x
///   t => (calc.cos(t), calc.sin(t))   a path; give its domain
///   ((0, 0), (1, 2), ...)         points, for instance rows of a csv file
///   (0, 1, ...), (0, 2, ...)      the x and the y values
/// A function may return none to leave a gap.
#let addplot(
  ..data,
  domain: auto, // of a function; auto is the whole axis
  samples: 200,
  color: auto, // auto is the colour of the text
  stroke: 0.8pt, // none for no line
  smooth: false, // a smooth curve through the points
  mark: none, // "*", "o", "x", "+", "-", "|", "asterisk", or "square",
  // "triangle", "diamond", filled with a * behind it
  mark-size: 2pt, // radius
  mark-repeat: 1, // only every n-th point
  only-marks: false,
  name: none, // for fillbetween
  legend: none,
  legend-mark-size: auto,
) = {
  let data = data.pos()
  assert(data.len() in (1, 2), message: "numodel-plot: addplot takes a function, points, or x and y values")
  let data = if data.len() == 2 { data.first().zip(data.last(), exact: true) } else { data.first() }
  let line = if stroke != none and not only-marks { complete(stroke, (thickness: 0.8pt, join: "round")) }
  ((
    kind: "plot", data: data, domain: domain, samples: samples,
    line: line, color: color, smooth: smooth,
    mark: mark, mark-size: mark-size, mark-repeat: mark-repeat,
    mark-line: if line == none { 0.4pt } else { line.thickness },
    name: name, legend: legend,
    legend-mark-size: if legend-mark-size == auto { mark-size } else { legend-mark-size },
  ),)
}

/// The legend text of the addplot or fillbetween before it.
#let addlegendentry(body) = ((kind: "legend", body: body),)

/// The area between two boundaries: each the name of an addplot, a
/// function, points, or a number for a horizontal line.
#let fillbetween(a, b, domain: auto, fill: luma(85%), legend: none) = {
  ((kind: "fill", between: (a, b), domain: domain, fill: fill, legend: legend),)
}

/// Text at a point in axis coordinates.  `anchor` is the side of the text
/// that is at the point, as in TikZ: "west" puts it to the right.
#let addnode(at, body, anchor: "center", sep: 1em / 3, halo: false) = {
  ((kind: "node", at: at, body: body, anchor: anchor, sep: sep, halo: halo),)
}

/// Anything else.  `draw` gets the dimensions of calcplotdims, with a
/// function `point` from axis coordinates to a position from the top left
/// of the axes:  addoverlay(d => place(line(start: (d.point)(0, 0), ...)))
#let addoverlay(draw) = ((kind: "overlay", draw: draw),)

// ----- Points -----

// The points of a function, a constant, or a list; none marks a gap.
#let sample(data, domain, samples) = {
  let points = if type(data) == function {
    let (from, to) = domain
    range(samples).map(i => {
      let t = from + (to - from) * i / calc.max(samples - 1, 1)
      let v = data(t)
      if type(v) == array or v == none { v } else { (t, v) }
    })
  } else if type(data) in (int, float) {
    domain.map(x => (x, data))
  } else { data }
  points.map(p => {
    if p == none { return none }
    let p = p.slice(0, 2).map(to-number)
    if p.any(v => v.is-nan() or v.is-infinite()) { none } else { p }
  })
}

// The runs of a polyline inside a rectangle.  Clipping the picture hides
// the rest as well, but near a pole of a function the coordinates become
// too large for a PDF viewer.
#let clip-runs(points, x0, y0, x1, y1) = {
  let runs = ()
  let run = ()
  let previous = none
  for p in points {
    if p == none or previous == none {
      if run != () { runs.push(run) }
      run = ()
    } else {
      // Liang-Barsky: the part t0..t1 of the segment that is inside.
      let (px, py) = previous
      let (dx, dy) = (p.at(0) - px, p.at(1) - py)
      let (t0, t1) = (0.0, 1.0)
      for (d, q) in ((-dx, px - x0), (dx, x1 - px), (-dy, py - y0), (dy, y1 - py)) {
        if d < 0 { t0 = calc.max(t0, q / d) }
        else if d > 0 { t1 = calc.min(t1, q / d) }
        else if q < 0 { t1 = -1.0 }
      }
      if t0 > 0 or t0 > t1 {
        if run != () { runs.push(run) }
        run = ()
      }
      if t0 <= t1 {
        if run == () { run.push((px + t0 * dx, py + t0 * dy)) }
        run.push(if t1 < 1 { (px + t1 * dx, py + t1 * dy) } else { p })
      }
    }
    previous = p
  }
  if run != () { runs.push(run) }
  runs
}

// The part of a line of points between two x values.
#let restrict(points, lo, hi) = {
  let points = points.filter(p => p != none)
  if points.len() > 1 and points.first().at(0) > points.last().at(0) { points = points.rev() }
  let out = ()
  for (p, q) in points.zip(points.slice(1)) {
    let ((px, py), (qx, qy)) = (p, q)
    if qx < lo or px > hi or px == qx { continue }
    let at(x) = (x, py + (qy - py) * (x - px) / (qx - px))
    if out == () { out.push(if px < lo { at(lo) } else { p }) }
    out.push(if qx > hi { at(hi) } else { q })
  }
  out
}

// ----- Shapes; all coordinates in cm -----

#let cm(p) = p.map(v => v * 1cm)

#let line-parts(run) = (curve.move(cm(run.first())), ..run.slice(1).map(p => curve.line(cm(p))))

// Catmull-Rom: through all points, with the tangent of the neighbours.
#let smooth-parts(run) = {
  let n = run.len()
  let tangent(i) = {
    let (a, b) = (run.at(calc.max(i - 1, 0)), run.at(calc.min(i + 1, n - 1)))
    (b.at(0) - a.at(0), b.at(1) - a.at(1))
  }
  (curve.move(cm(run.first())),)
  range(1, n).map(i => {
    let ((px, py), (qx, qy)) = (run.at(i - 1), run.at(i))
    let ((ax, ay), (bx, by)) = (tangent(i - 1), tangent(i))
    curve.cubic(cm((px + ax / 6, py + ay / 6)), cm((qx - bx / 6, qy - by / 6)), cm((qx, qy)))
  })
}

// pgf's plot marks for a radius of 1, y downward.
#let mark-strokes = (
  "x": (((-0.707, -0.707), (0.707, 0.707)), ((-0.707, 0.707), (0.707, -0.707))),
  "+": (((-1, 0), (1, 0)), ((0, -1), (0, 1))),
  "-": (((-1, 0), (1, 0)),),
  "|": (((0, -1), (0, 1)),),
  "asterisk": (((0, -1), (0, 1)), ((-0.866, -0.5), (0.866, 0.5)), ((-0.866, 0.5), (0.866, -0.5))),
)
#let mark-outlines = (
  square: ((-1, -1), (1, -1), (1, 1), (-1, 1)),
  triangle: ((0, -1), (0.866, 0.5), (-0.866, 0.5)),
  diamond: ((0, -1), (0.75, 0), (0, 1), (-0.75, 0)),
)

// All marks of a series as one curve: small files, and no darker spots
// where marks in a transparent colour overlap.
#let mark-curve(centers, mark, size, paint, thickness) = {
  let filled = mark.ends-with("*")
  let shape = if mark == "*" { "o" } else { mark.trim("*", at: end) }
  let known = ("o",) + mark-strokes.keys() + mark-outlines.keys()
  assert(shape in known, message: "numodel-plot: unknown mark " + repr(mark))
  let r = size / 1cm
  let parts = centers.map(((x, y)) => {
    let at(p) = (x + r * p.at(0), y + r * p.at(1))
    if shape == "o" {
      let k = 0.5523 // control points of a quarter circle
      let arc(..p) = curve.cubic(..p.pos().map(p => cm(at(p))))
      (
        curve.move(cm(at((1, 0)))),
        arc((1, k), (k, 1), (0, 1)),
        arc((-k, 1), (-1, k), (-1, 0)),
        arc((-1, -k), (-k, -1), (0, -1)),
        arc((k, -1), (1, -k), (1, 0)),
        curve.close(),
      )
    } else if shape in mark-strokes {
      mark-strokes.at(shape).map(s => line-parts(s.map(at)))
    } else {
      line-parts(mark-outlines.at(shape).map(at)) + (curve.close(),)
    }
  }).flatten()
  curve(fill: if filled { paint }, stroke: stroke(paint: paint, thickness: thickness), ..parts)
}

// Where the anchor of a box is, as fractions of its width and height.
#let anchor-fraction(anchor) = {
  let words = anchor.split(regex("[ -]"))
  assert(
    words.all(w => w in ("north", "south", "east", "west", "center")),
    message: "numodel-plot: unknown anchor " + repr(anchor),
  )
  (
    if "west" in words { 0 } else if "east" in words { 1 } else { 0.5 },
    if "north" in words { 0 } else if "south" in words { 1 } else { 0.5 },
  )
}
