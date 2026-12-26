// Diagrams and tables of computed values (\diagrammodel, \tablemodel).

#import "../../numodel-plot/lib.typ": addplot, drawplot
#import "../../numodel-plot/src/setup.typ" as plot-setup
#import "../../numodel-plot/src/unit.typ": unit-content
#import "expr.typ": fail
#import "model.typ": warn
#import "number.typ": shown-value
#import "setup.typ": current
#import "textmodel.typ": edges
#import "value.typ": data-of, mcoords, steps-of, variable

// "Ep, Ek" as well as ("Ep", "Ek").
#let names-of(args) = args.flatten().map(x => x.split(",")).flatten().map(x => x.trim()).filter(x => x != "")

// Okabe and Ito's colours, which are also different for the colour-blind,
// without the yellow; in this order they differ in print without colours.
#let series-colors = ("#000000", "#E69F00", "#0072B2", "#56B4E9", "#D55E00", "#CC79A7", "#009E73").map(rgb)

#let finite(x) = x != none and x == x and calc.abs(x) != float.inf
#let range-of(values) = {
  let values = values.filter(finite)
  if values == () { (0.0, 1.0) } else { (calc.min(..values), calc.max(..values)) }
}

/// A figure with computed values against one another:
///   #diagrammodel(ball, "T", "Y") <fall>
///   #diagrammodel(ball, "T", "Ep", "Ek", style: "line")
///   #diagrammodel((ball, half), "T", "Y")
///   #diagrammodel(ball, "T", "Y", addplot(t => 100 - 4.9 * t * t))
/// Variables with another unit than the first one are left out.  Several
/// models or variables get a colour each, and a legend.  What follows the
/// names goes to drawplot of numodel-plot, and so do its settings, such as
/// xcmmax: 8 and grid: none.
#let diagrammodel(
  models,
  x,
  ..args,
  style: "marks", // points, "line" or "both"
  legend: auto, // true, false, or the texts
  caption: auto, // y(t)-diagram; none for no caption
  figure: true, // false gives just the diagram
  placement: none, // of the figure: auto, top or bottom lets it float
  points: auto, // about how many points to draw, 0 for all; see plot-points
  plot: (:), // arguments for every addplot
  series: (), // the same for each series: ((color: red), (mark: "x"))
) = {
  let models = if type(models) == array { models } else { (models,) }
  let ys = names-of(args.pos().filter(a => type(a) == str or (type(a) == array and a.all(x => type(x) == str))))
  let elements = args.pos().filter(a => not (type(a) == str or (type(a) == array and a.all(x => type(x) == str))))
  if type(x) != str or ys == () { fail("diagrammodel needs names for both axes: diagrammodel(ball, \"T\", \"Y\")") }
  if style not in ("marks", "line", "both") { fail("diagrammodel: style is \"marks\", \"line\" or \"both\", not ", repr(style)) }
  for model in models {
    for name in (x,) + ys { let _ = variable(model, name, "diagrammodel") }
    let _ = steps-of(model, "diagrammodel")
  }

  // One y-axis has one unit.
  let first = models.first()
  let ys = ys.filter(y => {
    let same = first.at(y).atoms == first.at(ys.first()).atoms
    if not same { warn("diagrammodel: ", y, " has another unit than ", ys.first(), " and is left out") }
    same
  })
  let symbols = ys.map(y => first.at(y).text)
  let all = models.map(model => ys.map(y => (model, y))).join()
  let (xmin, xmax) = range-of(models.map(model => (model.at(x).min, model.at(x).max)).join())
  let (ymin, ymax) = range-of(all.map(((model, y)) => (model.at(y).min, model.at(y).max)).join())

  let (for-plot, own) = ((:), (:))
  for (key, value) in args.named() {
    if key in plot-setup.defaults and key != "decimal-separator" { for-plot.insert(key, value) } else { own.insert(key, value) }
  }
  let several = all.len() > 1
  let texts = if type(legend) == array { legend } else if type(legend) in (str, content) { (legend,) } else { () }
  let legends = if legend == auto { several } else { legend != false }
  let look = (
    marks: (only-marks: true, mark: "*", mark-size: 0.5pt, legend-mark-size: 2pt),
    line: (:),
    both: (mark: "*", mark-size: 0.5pt, legend-mark-size: 2pt),
  ).at(style)

  let diagram = context {
    let cfg = current(own)
    let most = if points == auto { cfg.plot-points } else { points }
    let curves = for (i, (model, y)) in all.enumerate() {
      let text = if not legends { none } else if i < texts.len() { texts.at(i) } else if not several { cfg.words.point } else {
        model.at(y).text
        if models.len() > 1 [ (#model.numodel.name)]
      }
      let data = mcoords(model, x, y, points: most).map(p => if p.all(finite) { p })
      addplot(
        data,
        ..look + (color: if several { series-colors.at(calc.rem(i, 7)) } else { auto }, legend: text)
          + plot + series.at(i, default: (:)),
      )
    }
    drawplot(
      xmin: xmin, xmax: xmax, ymin: ymin, ymax: ymax,
      xlabelqty: first.at(x).text, xlabelunit: first.at(x).unitraw,
      ylabelqty: symbols.join([, ]), ylabelunit: first.at(ys.first()).unitraw,
      decimal-separator: cfg.decimal-separator, ..for-plot,
      ..curves, ..elements,
    )
  }
  if not figure { return diagram }
  let caption = if caption == auto { [#symbols.join[, ]\(#first.at(x).text)-#context current(own).words.diagram] } else { caption }
  std.figure(diagram, caption: caption, placement: placement)
}

// ----- Tables -----

// "0,1,2,10-12", 3 or (0, 1, 2).
#let step-list(steps) = {
  if type(steps) == int { return (steps,) }
  if type(steps) == array { return steps }
  let wrong = "tablemodel: steps is a range and numbers such as \"0-5\" or \"0,1,2,10-12\", not " + repr(steps)
  if type(steps) != str { fail(wrong) }
  for part in steps.split(",") {
    let m = part.match(regex("^\s*(\d+)\s*(?:-\s*(\d+)\s*)?$"))
    if m == none { fail(wrong) }
    let (from, to) = m.captures
    if to == none { (int(from),) } else { range(int(from), int(to) + 1) }
  }
}

/// A table with computed values, a row for every step:
///   #tablemodel(ball, "T", "V", "Y", steps: "0-4")
/// The numbers are rounded like the variables.  row: "state" shows the
/// auxiliaries that belong to the stocks in that row, which a computation
/// step by step has only in the next step.
#let tablemodel(
  model,
  ..names,
  steps: "0-5",
  row: "step", // or "state"
  blank: false, // cells to fill in, when blanks is "open" ...
  given: 0, // ... except in the first column and this many rows
  decimals: (:), // per column, instead of the figures of the variable
  digits: (:), // significant figures per column
  table: (:), // arguments for the table, such as (inset: 4pt)
) = {
  let data = data-of(model, "tablemodel")
  let columns = names-of(names.pos())
  if columns == () { fail("tablemodel needs names of variables: tablemodel(", data.name, ", \"T\", \"V\")") }
  if row not in ("step", "state") { fail("tablemodel: row is \"step\" or \"state\", not ", repr(row)) }
  for name in columns + decimals.keys() + digits.keys() { let _ = variable(model, name, "tablemodel") }
  let all = steps-of(model, "tablemodel")
  let rows = step-list(steps)
  context {
    let cfg = current(names.named())
    let head = columns.map(name => {
      let v = data.vars.at(name)
      strong({
        v.symbol
        if v.atoms != () [ (#math.equation(unit-content(v.atoms, cfg.per-mode)))]
      })
    })
    let cells = ()
    for (i, step) in rows.enumerate() {
      for (j, name) in columns.enumerate() {
        let v = data.vars.at(name)
        let hidden = blank and cfg.blanks == "open" and j > 0 and i >= given
        let step = if row == "state" and v.type == "aux" and data.system == none { step + 1 } else { step }
        let value = all.at(name).at(step, default: none)
        let round = if name in decimals { (decimals: decimals.at(name)) } else { digits.at(name, default: v.digits) }
        // An empty cell is as high as the others.
        cells.push(if value == none or hidden { sym.zws } else { shown-value(value, round, (), sep: cfg.sep) })
      }
    }
    set text(..edges)
    let style = (inset: (x: 0.6em, y: 0.25em), stroke: 0.4pt, align: center + horizon) + cfg.table-style + table
    std.table(columns: columns.len(), ..style, std.table.header(..head), ..cells)
  }
}
