// The text model: numbered rules on the left, start values on the right
// (\textmodel).

#import "display.typ": assign, assignment, condition, rewrite, sentence, verbatim
#import "setup.typ": current
#import "value.typ": data-of, start-content

#let given(x) = x not in (none, auto)
#let as-content(x) = if type(x) == str { eval(x, mode: "math") } else { [#x] }

// ----- The rows with rules -----

// v becomes dv/dt in a model for RK4.
#let derivative(symbol, time) = math.frac(math.upright("d") + symbol, math.upright("d") + time)

// The rows of one part of the program; the first gets a number.  A row is
// (level, body): the body moves to the right for every condition around
// it.  Without a level it is the user's own content.
#let program-rows(row, data, symbols, cfg) = {
  let hidden = "blank" in row and row.blank and cfg.blanks == "open"
  let words = cfg.words
  let typed = words.at("verbatim", default: false)
  let degrees = data.settings.angles == "degrees"
  if row.kind == "text" { return ((none, row.body),) }
  if row.kind == "stop" {
    if given(row.alias) and not hidden { return ((none, as-content(row.alias)),) }
    let test = if hidden { math.equation(cfg.blank-mark) } else if typed { verbatim(row.tokens, symbols) } else {
      condition(rewrite(row.tree, degrees), symbols, cfg)
    }
    if typed { return ((0, raw(words.stop) + h(0.5em) + test),) }
    return ((0, sentence(words.at("if"), test, words.then, words.stop, words.endif)),)
  }

  // A stock of an RK4 model is shown by its rate.
  let rate = if data.system != none { data.system.stocks.find(((name, _)) => name == row.target) }
  let left = if given(row.aliasleft) { as-content(row.aliasleft) } else if rate != none {
    derivative(symbols.at(row.target), symbols.at(data.system.time))
  } else { symbols.at(row.target) }
  if hidden { return ((0, math.equation(left + assign + cfg.blank-mark)),) }
  if given(row.alias) { return ((none, as-content(row.alias)),) }
  if given(row.aliasright) { return ((0, math.equation(left + assign + as-content(row.aliasright))),) }
  if typed and rate == none { return ((0, math.equation(left) + raw(" = ") + verbatim(row.tokens, symbols)),) }
  let tree = rewrite(if rate != none { rate.last() } else { row.tree }, degrees)
  assignment(left, tree, symbols, cfg, rows: row.multiline)
}
// A row that is too long for its column goes on a little to the right.
#let hang = 1.5em
#let laid-out(level, body) = if level == none { body } else { pad(left: level * 1em + hang, h(-hang) + body) }

// ----- The start values -----

#let start-cell(v, cfg) = {
  let hidden = v.blank and cfg.blanks == "open"
  if given(v.alias) and not hidden { return as-content(v.alias) }
  let left = if given(v.aliasleft) { as-content(v.aliasleft) } else { v.symbol }
  let right = if hidden { cfg.blank-mark } else if given(v.aliasright) { as-content(v.aliasright) } else {
    start-content(v, cfg, units: cfg.units)
  }
  math.equation(left + $=$.body + right)
}

// ----- The table -----

// Every line is as high as this, so that a subscript or an exponent does
// not change the distance between the rows.
#let edges = (top-edge: 0.8em, bottom-edge: -0.3em)
#let marks = counter("numodel:textmodel")

/// The rules and the start values of a model as a table:
///   #textmodel(ball)
///   #textmodel(ball, units: false, blanks: "filled")
/// Every setting of numodelsetup can be given for this table only.  With
/// breakable: false the table stays on one page; `table` takes arguments
/// for the table, such as (inset: 4pt).
#let textmodel(model, breakable: true, table: (:), ..keys) = {
  let data = data-of(model, "textmodel")
  marks.step()
  context {
    let cfg = current(keys.named()) + (text: (font: text.font, weight: text.weight))
    // The baseline of a box is its lower edge before Typst 0.15, so a mark
    // in a box has to end at the baseline of its text.
    cfg.blank-mark = text(top-edge: "cap-height", bottom-edge: "baseline", cfg.blank-mark)
    let words = cfg.words
    let symbols = data.vars.pairs().map(((name, v)) => ((name): v.symbol)).join()

    let rules = ()
    for row in data.program {
      for (i, line) in program-rows(row, data, symbols, cfg).enumerate() { rules.push((i == 0, ..line)) }
    }
    let starts = data.vars.values().filter(v => v.value != none).map(v => start-cell(v, cfg))
    let count = calc.max(rules.len(), starts.len())

    let id = marks.get().first()
    let mark(label) = [#metadata(id)#label]
    let passed(label) = query(selector(label).before(here())).any(m => m.value == id)
    // Next to something high, such as a large fraction, the other cells get
    // its height, so that the baselines of a row are level.
    let line = (edges.top-edge - edges.bottom-edge).to-absolute()
    let deep = 9em.to-absolute()
    let strut(..cells) = {
      for x in cells.pos() {
        if x == none { continue }
        let height = measure(text(..edges, box(x))).height
        if height > line + 0.1pt {
          let ascent = measure(text(top-edge: edges.top-edge, bottom-edge: -deep, box(x))).height - deep
          box(width: 0pt, height: height, baseline: height - ascent)
        }
      }
    }
    let number = 0
    let cells = ()
    for i in range(count) {
      let (first, level, line) = rules.at(i, default: (false, none, none))
      if first { number += 1 }
      let start = starts.at(i, default: none)
      cells.push([#if i == 0 { mark(<numodel:first-row>) }#if i == count - 1 { mark(<numodel:last-row>) }#strut(line, start)#if first [#number]])
      cells.push(laid-out(level, [#strut(start)#line]))
      cells.push([#strut(line)#start])
    }
    // Only there where the table does go on.
    let note(shown, side, body) = std.table.cell(
      colspan: 3, inset: 0pt, align: side,
      context if shown() { block(inset: (y: 0.4em), text(..edges, size: 0.9em, body)) },
    )
    let running = breakable and count > 1
    let style = (inset: (x: 0.6em, y: 0.383em), stroke: none, align: (right + top, left + top, left + top)) + cfg.table-style + table
    set text(..edges)
    set par(leading: 0.5em, justify: false)
    let body = std.table(
      columns: 3,
      ..style,
      std.table.vline(x: 1, start: if running { 1 } else { 0 }, end: count + if running { 2 } else { 1 }, stroke: 0.4pt),
      std.table.vline(x: 2, start: if running { 1 } else { 0 }, end: count + if running { 2 } else { 1 }, stroke: 0.4pt),
      std.table.header(
        ..if running { (note(() => passed(<numodel:first-row>), left, words.continued),) },
        [], strong(words.model + if data.system != none { " (RK4)" }), strong(words.start),
        std.table.hline(stroke: 0.4pt),
      ),
      ..cells,
      ..if running {
        (std.table.footer(note(() => not passed(<numodel:last-row>), right, words.next-page)),)
      },
    )
    align(center, block(breakable: breakable, body))
  }
}
