// The graphic model: a Forrester diagram that follows from the rules
// (\graphicmodel).

#import "draw.typ": bent, block-of, causal, disc, label, path, picture, pipe, plus, polygon, spot, steered, straight
#import "flow.typ": classify, is-unnamed
#import "layout.typ": arrange, causal-arrows, flow-styles
#import "model.typ": warn
#import "setup.typ": current
#import "value.typ": data-of

// The line around a node.
#let line = 0.8

// How the diagram styles draw what is not set separately.
#let style-of(cfg) = {
  let forrester = cfg.diagram-style == "forrester"
  let choose(value, default) = if value == auto { default } else { value }
  (
    hollow: choose(cfg.flowarrow-style, if forrester { "hollow" } else { "filled" }) == "hollow",
    valve: choose(cfg.valve-style, if forrester { "valve" } else { "edu" }),
    cloud: choose(cfg.flowarrow-cloud-tip, forrester),
  )
}

// Everything in the diagram, as shapes.
#let shapes-of(data, cfg, em) = {
  let vars = data.vars
  let rules = data.program.filter(row => row.kind == "rule")
  let found = classify(vars, rules.map(row => (row.target, row.tokens)))
  let style = cfg.diagram-style
  let layout = arrange(
    vars.pairs().map(((name, v)) => ((name): (type: v.type, x: v.gridx, y: v.gridy))).join(default: (:)),
    found, style: style, columns: cfg.gridmaxx,
  )
  let flows = layout.flows
  for warning in layout.warnings { warn("model ", data.name, ", graphic model: ", warning) }
  let needs = (:)
  for row in rules {
    let used = row.tokens.filter(tk => tk.t == "var").map(tk => tk.s)
    needs.insert(row.target, vars.keys().filter(name => name != row.target and name in used))
  }
  let arrows = causal-arrows(vars, flows, needs, layout.spots, style: style)

  let look = style-of(cfg)
  let (dx, dy) = (cfg.graphscalex * 1cm / 1pt, cfg.graphscaley * 1cm / 1pt)
  let place-of(id) = {
    let (x, y) = layout.spots.at(id)
    (x * dx, y * dy)
  }
  // A name in letters of `scale` em; `fit` gives the factor that makes it
  // small enough for its shape.
  let sized(symbol, scale, fit) = {
    let set-in(scale) = text(size: scale * em * 1pt, top-edge: "bounds", bottom-edge: "bounds", symbol)
    let size = measure(set-in(scale))
    let factor = calc.clamp(fit(size.width / 1pt, size.height / 1pt), 0.6, 1.0)
    let body = set-in(scale * factor)
    let size = if factor < 1 { measure(body) } else { size }
    (body, size, size.width / 1pt, size.height / 1pt)
  }

  // ----- Nodes -----

  let nodes = (:) // id -> its edge, for the arrows
  let (back, pipes, front) = ((), (), ())

  // A node grows with its name up to 0.8 of a cell for a stock and 0.7
  // for a circle; a longer name gets smaller letters.
  let stock(at, symbol) = {
    let widest = calc.max(3 * em, 0.8 * dx)
    let (body, size, w, h) = sized(symbol, 0.9, (w, h) => (widest - 0.6 * em) / calc.max(w, 1.0))
    let half = (
      calc.max(3 * em, calc.min(w + 0.6 * em, widest)) / 2,
      calc.max(2 * em, h + 0.6 * em) / 2,
    )
    ((at: at, half: half.map(x => x + line / 2)), block-of(at, half, width: line) + label(at, body, size))
  }
  let round(at, symbol, scale, sep, fill: none) = {
    let widest = calc.max(2 * em, 0.7 * dx)
    // The factor f for which f w + 2 sep by f h + 2 sep fits in the circle.
    let fit(w, h) = {
      let (a, b, c) = (w * w + h * h, 4 * sep * (w + h), 8 * sep * sep - widest * widest)
      if a == 0 { 1.0 } else { (calc.sqrt(calc.max(b * b - 4 * a * c, 0.0)) - b) / (2 * a) }
    }
    let (body, size, w, h) = sized(symbol, scale, fit)
    let r = calc.clamp(calc.norm(w + 2 * sep, h + 2 * sep), 2 * em, widest) / 2
    ((at: at, r: r + line / 2), disc(at, r, width: line, fill: fill) + label(at, body, size))
  }
  // On a vertical pipe (`upright`) the triangles of the symbol are left
  // and right.
  let valve(at, symbol, upright: false) = {
    if look.valve == "valve" {
      let (w, h) = (em / 2, em)
      let (x, y) = at
      if upright {
        return ((at: at, half: (h, w)), {
          polygon((x - h, y - w), (x - h, y + w), at, width: line, fill: white)
          polygon((x + h, y - w), (x + h, y + w), at, width: line, fill: white)
        })
      }
      return ((at: at, half: (w, h)), {
        polygon((x - w, y + h), (x + w, y + h), at, width: line, fill: white)
        polygon((x - w, y - h), (x + w, y - h), at, width: line, fill: white)
      })
    }
    if look.valve == "circle" or symbol == none {
      return ((at: at, r: em + line / 2), disc(at, em, width: line, fill: white))
    }
    round(at, symbol, 0.9, 0.3 * em, fill: white)
  }

  let is-valve(name) = name in flows.valve-for or name in flows.outvalve-for or name in flows.between-valve
  let apart = style in flow-styles
  for (name, v) in vars {
    if v.type == "system" or name not in layout.spots or (is-valve(name) and not apart) { continue }
    let at = place-of(name)
    let (node, shapes) = if v.type == "stock" { stock(at, v.symbol) } else { round(at, v.symbol, 0.75, 2) }
    if v.type == "constant" {
      let (x, y) = at
      for side in (-1, 1) {
        let from = x + side * node.r
        shapes += path((from, y), (((from + side * 3mm / 1pt, y),),), width: line)
      }
    }
    nodes.insert(name, node)
    back += shapes
  }

  // ----- Flows, each with its valve -----

  // The valve of a variable is that variable itself, or apart from it.
  let valve-id(valve) = if is-unnamed(valve) or not apart { valve } else { valve + ":v" }
  let cloud-of(stock, side) = {
    let own = vars.at(stock).cloud
    if if own == auto { look.cloud } else { own } { side }
  }
  let side(name, sign) = plus(nodes.at(name).at, (sign * nodes.at(name).half.first(), 0.0))
  // On the line around the stock.
  let entry(stock) = plus(side(stock, -1), (line / 2, 0.0))
  let into(at, stock) = pipe(plus(at, (-3 * em, 0.0)), ((entry(stock),),), em, look.hollow, clouds: cloud-of(stock, "in"))
  let out(stock, at) = pipe(side(stock, 1), ((plus(at, (3.9 * em, 0.0)),),), em, look.hollow, clouds: cloud-of(stock, "out"))
  // The same with the valve above the stock.  The open end of an outflow is
  // a little shorter, so that it stays clear of the next row.
  let top(name) = plus(nodes.at(name).at, (0.0, nodes.at(name).half.last()))
  let down(at, stock) = pipe(plus(at, (0.0, 3 * em)), ((plus(top(stock), (0.0, -line / 2)),),), em, look.hollow, clouds: cloud-of(stock, "in"))
  let up(stock, at) = pipe(top(stock), ((plus(at, (0.0, 3.4 * em)),),), em, look.hollow, clouds: cloud-of(stock, "out"))
  let between(source, at, target, returning, forward) = {
    if not returning { return pipe(side(source, 1), ((entry(target),),), em, look.hollow) }
    // Over the row above, back to a stock on the left or on to one on the
    // right.
    let to = if forward { 1 } else { -1 }
    let corner(name, sign) = plus(nodes.at(name).at, (sign * (nodes.at(name).half.first() - 2), nodes.at(name).half.last()))
    let (start, end) = (corner(source, to), plus(corner(target, -to), (0.0, -line / 2)))
    pipe(start, (
      steered(start, (0.0, 1.0), at, (to * 1.0, 0.0)),
      steered(at, (to * 1.0, 0.0), end, (0.0, -1.0)),
    ), em, look.hollow)
  }
  // The other stocks of a shared valve: an arc below the row.
  let arc(a, b) = {
    let (start, part) = bent(a, b, -30deg)
    pipe(start, (part,), em, look.hollow)
  }

  let named = vars.keys().filter(is-valve) + flows.unnamed-between.keys()
  for name in named {
    let id = valve-id(name)
    if id not in layout.spots { continue }
    let at = place-of(id)
    let upright = name in flows.above
    pipes += if name in flows.valve-for { (if upright { down } else { into })(at, flows.valve-for.at(name)) } else if name in flows.outvalve-for {
      (if upright { up } else { out })(flows.outvalve-for.at(name), at)
    } else { between(flows.between-valve.at(name), at, flows.between-target.at(name), name in layout.returns, name in flows.forward) }
    for target in flows.extra-targets.at(name, default: ()) { pipes += arc(spot(at), nodes.at(target)) }
    for source in flows.extra-sources.at(name, default: ()) { pipes += arc(nodes.at(source), spot(at)) }
    let (node, shapes) = valve(at, if name in vars { vars.at(name).symbol }, upright: upright)
    nodes.insert(id, node)
    front += shapes
  }
  for (map, suffix) in ((flows.phantom-valve, ":sv"), (flows.phantom-outvalve, ":so")) {
    for stock in map.keys() {
      let id = stock + suffix
      if id not in layout.spots { continue }
      let at = place-of(id)
      let upright = id in flows.above
      pipes += if suffix == ":sv" { (if upright { down } else { into })(at, stock) } else { (if upright { up } else { out })(stock, at) }
      let (node, shapes) = valve(at, none, upright: upright)
      nodes.insert(id, node)
      front += shapes
    }
  }

  // ----- Causal arrows; those to a valve last -----

  let arrow((from, to, bend, valve)) = {
    let (a, b) = (nodes.at(from), nodes.at(to))
    causal(if bend == "none" { straight(a, b) } else { bent(a, b, if bend == "left" { 30deg } else { -30deg }) }, em)
  }
  let drawn = arrows.filter(a => a.from in nodes and a.to in nodes)
  let to-nodes = drawn.filter(a => not a.valve).map(arrow).join(default: ())
  let to-valves = drawn.filter(a => a.valve).map(arrow).join(default: ())
  back + pipes + front + to-nodes + to-valves
}

/// The diagram of a model; the rules tell what is in it, and the order of
/// the variables where it stands:
///   #graphicmodel(ball)
///   #graphicmodel(ball, diagram-style: "forrester", graphscalex: 2.5)
/// It is a box in the text, like an image.
#let graphicmodel(model, ..keys) = {
  let data = data-of(model, "graphicmodel")
  context {
    let cfg = current(keys.named())
    set text(style: "normal", weight: "regular")
    context picture(shapes-of(data, cfg, text.size / 1pt))
  }
}
