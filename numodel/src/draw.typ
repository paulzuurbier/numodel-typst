// Drawing for the graphic model: points, curves, pipes and arrow tips.
//
// A point is (x, y) in pt with y upwards.  Shapes are collected first and
// drawn when their bounds are known, so that the picture gets exactly the
// size of what is in it.  The curves and tips are those of TikZ.

#let plus(p, q, by: 1.0) = (p.at(0) + by * q.at(0), p.at(1) + by * q.at(1))
#let minus(p, q) = plus(p, q, by: -1.0)
#let norm(p) = calc.sqrt(p.at(0) * p.at(0) + p.at(1) * p.at(1))
#let direction(p) = {
  let l = norm(p)
  if l == 0 { (1.0, 0.0) } else { (p.at(0) / l, p.at(1) / l) }
}
#let turned((x, y), angle) = {
  let (c, s) = (calc.cos(angle), calc.sin(angle))
  (x * c - y * s, x * s + y * c)
}

// ----- Shapes -----

// A path: its first point and then (end,) for a line or (control,
// control, end) for a curve.
#let path(start, parts, width: none, fill: none, stroke: black, closed: false) = ((
  kind: "path", start: start, parts: parts, width: width, fill: fill, stroke: stroke, closed: closed,
),)
#let polygon(..points, fill: none, width: none) = {
  let points = points.pos()
  path(points.first(), points.slice(1).map(p => (p,)), width: width, fill: fill, closed: true)
}
#let disc(at, radius, width: none, fill: none) = ((kind: "disc", at: at, r: radius, width: width, fill: fill),)
#let block-of(at, half, width: none, fill: none) = ((kind: "rect", at: at, half: half, width: width, fill: fill),)
#let label(at, body, size) = ((kind: "label", at: at, body: body, size: size),)

// The lowest and highest value of a curve along one axis.
#let extremes(a, b, c, d) = {
  let at(t) = {
    let u = 1 - t
    u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d
  }
  // The derivative, p t^2 + q t + r.
  let (p, q, r) = (d - a + 3 * (b - c), 2 * (a - 2 * b + c), b - a)
  let roots = if calc.abs(p) < 1e-9 { if calc.abs(q) < 1e-9 { () } else { (-r / q,) } } else {
    let disc = q * q - 4 * p * r
    if disc < 0 { () } else { (1, -1).map(s => (-q + s * calc.sqrt(disc)) / (2 * p)) }
  }
  let values = (a, d) + roots.filter(t => t > 0 and t < 1).map(at)
  (calc.min(..values), calc.max(..values))
}
// The corners of the box around a shape.
#let bounds(shape) = {
  let half = if shape.at("width", default: none) == none { 0.0 } else { shape.width / 2 }
  if shape.kind == "disc" {
    let r = shape.r + half
    return (plus(shape.at, (-r, -r)), plus(shape.at, (r, r)))
  }
  if shape.kind == "rect" {
    let (w, h) = shape.half
    return (plus(shape.at, (-w - half, -h - half)), plus(shape.at, (w + half, h + half)))
  }
  if shape.kind == "label" {
    let (w, h) = (shape.size.width / 2pt, shape.size.height / 2pt)
    return (plus(shape.at, (-w, -h)), plus(shape.at, (w, h)))
  }
  let (xs, ys) = shape.start.map(x => (x,))
  let from = shape.start
  for part in shape.parts {
    if part.len() == 1 {
      xs.push(part.first().at(0))
      ys.push(part.first().at(1))
    } else {
      let (b, c, d) = part
      xs += extremes(from.at(0), b.at(0), c.at(0), d.at(0))
      ys += extremes(from.at(1), b.at(1), c.at(1), d.at(1))
    }
    from = part.last()
  }
  ((calc.min(..xs) - half, calc.min(..ys) - half), (calc.max(..xs) + half, calc.max(..ys) + half))
}

// The picture, as a box in the text.
#let picture(shapes) = {
  if shapes == () { return none }
  let corners = shapes.map(bounds)
  let left = calc.min(..corners.map(c => c.at(0).at(0)))
  let bottom = calc.min(..corners.map(c => c.at(0).at(1)))
  let right = calc.max(..corners.map(c => c.at(1).at(0)))
  let top = calc.max(..corners.map(c => c.at(1).at(1)))
  let at((x, y)) = ((x - left) * 1pt, (top - y) * 1pt)
  let line-of(shape) = if shape.width != none {
    (paint: shape.at("stroke", default: black), thickness: shape.width * 1pt, join: "miter", miter-limit: 10)
  }
  let content(shape) = {
    if shape.kind == "path" {
      place(curve(
        fill: shape.fill, stroke: line-of(shape),
        curve.move(at(shape.start)),
        ..shape.parts.map(part => if part.len() == 1 { curve.line(at(part.first())) } else { curve.cubic(..part.map(at)) }),
        ..if shape.closed { (curve.close(mode: "straight"),) },
      ))
    } else if shape.kind == "disc" {
      let (x, y) = at(shape.at)
      let r = shape.r * 1pt
      place(dx: x - r, dy: y - r, circle(radius: r, fill: shape.fill, stroke: line-of(shape)))
    } else if shape.kind == "rect" {
      let (x, y) = at(shape.at)
      let (w, h) = shape.half.map(x => x * 1pt)
      place(dx: x - w, dy: y - h, rect(width: 2 * w, height: 2 * h, fill: shape.fill, stroke: line-of(shape)))
    } else {
      let (x, y) = at(shape.at)
      let (width, height) = shape.size
      place(dx: x - width / 2, dy: y - height / 2, box(width: width, height: height, shape.body))
    }
  }
  box(width: (right - left) * 1pt, height: (top - bottom) * 1pt, for shape in shapes { content(shape) })
}

// ----- Nodes and what runs between them -----

// A node is (at, r) for a circle, (at, half) for a rectangle, both with
// the line around it; r = 0 is a point.
#let spot(at) = (at: at, r: 0.0)
// Where a line in this direction leaves a node.
#let edge(node, towards) = {
  let u = direction(towards)
  let reach = if "r" in node { node.r } else {
    let (w, h) = node.half
    calc.min(
      ..if calc.abs(u.at(0)) > 1e-9 { (w / calc.abs(u.at(0)),) },
      ..if calc.abs(u.at(1)) > 1e-9 { (h / calc.abs(u.at(1)),) },
    )
  }
  plus(node.at, u, by: reach)
}

// A line is a start and one part, as in `path`.
#let straight(a, b) = {
  let d = minus(b.at, a.at)
  (edge(a, d), (edge(b, minus((0.0, 0.0), d)),))
}
#let looseness = 0.3915
// Leaves a at an angle to the left of the straight line, and enters b at
// the same angle.
#let bent(a, b, angle) = {
  let d = minus(b.at, a.at)
  let start = edge(a, turned(d, angle))
  let end = edge(b, turned(minus((0.0, 0.0), d), -angle))
  let across = minus(end, start)
  let (u, reach) = (direction(across), looseness * norm(across))
  (start, (plus(start, turned(u, angle), by: reach), plus(end, turned(u, 180deg - angle), by: reach), end))
}
// From one point to another with a given direction at both ends.
#let steered(start, out, end, into) = {
  let reach = looseness * norm(minus(end, start))
  (plus(start, out, by: reach), plus(end, into, by: -reach), end)
}

// The direction in which a path arrives at its end.
#let arrival(start, parts) = {
  let before = parts.last().at(-2, default: if parts.len() > 1 { parts.at(-2).last() } else { start })
  direction(minus(parts.last().last(), before))
}
// The same path, shorter at the end.
#let shortened(start, parts, by) = {
  let end = plus(parts.last().last(), arrival(start, parts), by: -by)
  parts.slice(0, -1) + (parts.last().slice(0, -1) + (end,),)
}
// A tip: a filled triangle, with a notch at the back.
#let tip(at, u, length, half, notch: 0.0) = {
  let side = (-u.at(1), u.at(0))
  let back = plus(at, u, by: -length)
  polygon(at, plus(back, side, by: half), plus(back, u, by: notch), plus(back, side, by: -half), fill: black)
}

// ----- Clouds -----

// Nine arcs around a point on the axis, 1.5 em long; `at` is the end of
// the pipe and u the direction away from it.
#let cloud(at, u, em) = {
  let puff = 0.22 * em
  let side = (-u.at(1), u.at(0))
  let place(p) = plus(plus(at, u, by: p.at(0)), side, by: p.at(1))
  let here = (0.0, 0.0)
  let parts = ()
  let arcs = ((180, 90), (225, 45), (180, 0), (135, -45), (90, -90), (45, -135), (0, -180), (-45, -225), (-90, -180))
  // A quarter of a circle as a curve.
  let k = 0.5522847 * puff
  for (from, to) in arcs {
    let quarters = int((from - to) / 90)
    for i in range(quarters) {
      let (a, b) = ((from - 90 * i) * 1deg, (from - 90 * (i + 1)) * 1deg)
      let radius(a) = (puff * calc.cos(a), puff * calc.sin(a))
      let along(a) = (k * calc.sin(a), -k * calc.cos(a))
      let centre = minus(here, radius(a))
      let end = plus(centre, radius(b))
      parts.push((plus(here, along(a)), minus(end, along(b)), end).map(place))
      here = end
    }
  }
  path(at, parts, width: 0.3, fill: white, closed: true)
}

// ----- Pipes and arrows -----

// A pipe along a path; `clouds` is "in", "out" or none.
#let pipe(start, parts, em, hollow, clouds: none) = {
  let length = 1.5021 * em
  let end = parts.last().last()
  let u = arrival(start, parts)
  // The tip is wider than the pipe.
  let (long, half) = if hollow { (0.95 * em, calc.max(0.273 * em, 2.8)) } else { (0.86 * em, 0.305 * em) }
  let extra = ()
  if clouds == "in" {
    let v = direction(minus(start, parts.first().first()))
    start = plus(start, v, by: -length)
    extra = cloud(start, v, em)
  } else if clouds == "out" {
    parts = shortened(start, parts, length)
    end = parts.last().last()
    extra = cloud(end, u, em)
  }
  // The pipe ends inside the tip.
  let shaft = shortened(start, parts, long - 0.05 * em)
  if hollow {
    path(start, shaft, width: 5.0)
    path(start, shaft, width: 3.0, stroke: white)
  } else { path(start, shaft, width: 3.0) }
  extra
  tip(end, u, long, half)
}

// A thin arrow: who needs whose value.
#let causal(line, em) = {
  let (start, part) = line
  path(start, shortened(start, (part,), 0.3 * em), width: 0.8)
  tip(part.last(), arrival(start, (part,)), 0.5 * em, 0.1875 * em, notch: 0.1625 * em)
}
