// Places on the grid of the graphic model: stocks and their valves on the
// bottom row, the auxiliaries above them, the constants on top.
//
// This is auto_layout and causals of numodel.lua.  Every element has an
// id: "V" for a variable, "V:v" for the valve of a variable that keeps a
// circle of its own, "V:sv" and "V:so" for the unnamed valves in front of
// and after stock V, "V:ub" for an unnamed valve between two stocks.
//
// The state that is passed around:
//   spots     id -> (x, y)
//   occupied  "x,y" -> id, or the id that has reserved the cell
//   returns   valve -> (lo, hi, y), the cells of a flow that runs back
//   above     valve -> the stock below it; its pipe is vertical
//   crossings stock -> the cell above it, when that pipe runs through it
//   cursor    the next free column

#import "flow.typ": is-unnamed, unnamed

#let cell(x, y) = str(x) + "," + str(y)

// The cells a position takes, per axis: up to 1.25 cell 1, from 1.25 to
// 1.75 cells 1 and 2, then cell 2.  An element there keeps at least three
// quarters of a column from the automatic ones.
#let grid-cells(v) = {
  let low = calc.floor(v)
  let rest = v - low
  if rest < 0.25 { (low,) } else if rest > 0.75 { (low + 1,) } else { (low, low + 1) }
}
#let cells-at((x, y)) = {
  for x in grid-cells(x) {
    for y in grid-cells(y) { (cell(x, y),) }
  }
}

#let natural-row = (stock: 0, aux: 1, constant: 2)
#let flow-styles = ("forrester", "edu")

// Move what was placed automatically on row `from` and above it up: one
// row, or more when an element would land on a fixed one.  With `only`,
// just these variables.
#let shift-up(m, from, fixed, only: none) = {
  let moving = m.spots.keys().filter(id => (
    id not in fixed and m.spots.at(id).last() >= from and (only == none or id in only)
  ))
  let running = if only == none { m.returns.keys().filter(id => m.returns.at(id).y >= from) } else { () }
  let crossing = if only == none { m.crossings.keys().filter(id => m.crossings.at(id).last() >= from) } else { () }
  // Their cells, with the id that marks each of them.
  let cells(by) = {
    for id in moving {
      let (x, y) = m.spots.at(id)
      ((cell(x, y + by), id),)
    }
    for id in running {
      let (lo, hi, y) = m.returns.at(id)
      for x in range(lo, hi + 1) { ((cell(x, y + by), id + ":rv"),) }
    }
    for id in crossing {
      let (x, y) = m.crossings.at(id)
      ((cell(x, y + by), id + ":up"),)
    }
  }
  let here = cells(0)
  if here == none { return m }
  let own = here.map(array.first)
  let by = 1
  while cells(by).any(((c, _)) => c in m.occupied and c not in own) { by += 1 }
  for (c, id) in here {
    if m.occupied.at(c, default: none) == id { let _ = m.occupied.remove(c) }
  }
  for (c, id) in cells(by) { m.occupied.insert(c, id) }
  for id in moving { m.spots.at(id).last() += by }
  for id in running { m.returns.at(id).y += by }
  for id in crossing { m.crossings.at(id).last() += by }
  m
}

// `vars`: name -> (type, x, y), with x and y none for an automatic place.
// Returns (spots, occupied, returns, roles, overlaps, warnings, flows),
// where `flows` has the valves that are drawn, `above`, and in `forward` the
// flows of `returns` that run to the right.
#let arrange(vars, flows, style: "tight", columns: 0) = {
  let names = vars.keys()
  let F = flows
  let wrap = columns > 0
  let keep = style in flow-styles
  let type-of(name) = vars.at(name).type
  let placed-by-user(name) = vars.at(name).x != none
  // An unnamed valve, beside or above a stock or between two, is its own id.
  let no-name(flow) = flow.ends-with(":sv") or flow.ends-with(":so")
  let valve-id(flow) = if keep and not is-unnamed(flow) and not no-name(flow) { flow + ":v" } else { flow }
  let has-valve-role(name) = name in F.valve-for or name in F.outvalve-for or name in F.between-valve

  let occupy(m, spot, id) = {
    for c in cells-at(spot) { m.occupied.insert(c, id) }
    m
  }
  let reserve(m, spot, id) = {
    for c in cells-at(spot) { if c not in m.occupied { m.occupied.insert(c, id) } }
    m
  }
  let put(m, id, spot) = {
    m.spots.insert(id, spot)
    occupy(m, spot, id)
  }

  // Fixed positions on the same spot are drawn as asked, with a warning.
  // Less than 3/4 of a cell apart in both directions counts.
  let note-overlap(m, spot, id) = {
    let near(a, b) = calc.abs(a - b) < 0.75
    let other = m.fixed.find(f => near(f.spot.first(), spot.first()) and near(f.spot.last(), spot.last()))
    if other != none { m.overlaps.push((spot: spot, a: other.id, b: id)) }
    m.fixed.push((id: id, spot: spot))
    m
  }

  let m = (spots: (:), occupied: (:), returns: (:), above: (:), crossings: (:), cursor: 0, fixed: (), overlaps: (), warnings: ())
  for name in names {
    let (type, x, y) = vars.at(name)
    if type == "system" or x == none { continue }
    let spot = (x, if y == none { natural-row.at(type) } else { y })
    m = put(note-overlap(m, spot, name), name, spot)
  }
  let fixed-names = m.spots.keys()

  // The automatic variables on rows of their own.
  let own-row(kind) = names.filter(name => (
    type-of(name) == kind and not placed-by-user(name) and (keep or not has-valve-role(name))
  ))
  let (constants, auxiliaries) = (own-row("constant"), own-row("aux"))

  // Room beside a fixed stock for its valves, which are placed last.
  for name in names {
    if type-of(name) != "stock" or not placed-by-user(name) { continue }
    let (x, y) = m.spots.at(name)
    if name in F.inflow or name in F.phantom-valve { m = reserve(m, (x - 1, y), name + ":in") }
    if name in F.outflow or name in F.phantom-outvalve { m = reserve(m, (x + 1, y), name + ":out") }
  }

  // ----- Chains: stocks linked by flows stand together on one row. -----

  // The stock before S in its chain, or none; a fixed stock is in no chain.
  let before(S) = {
    let valve = F.inflow.at(S, default: none)
    if valve == none { return none }
    let source = F.between-valve.at(valve, default: none)
    if source != none and F.between-target.at(valve) == S and F.outflow.at(source, default: none) == valve and not placed-by-user(source) { source }
  }
  let after(S) = {
    let valve = F.outflow.at(S, default: none)
    if valve == none or F.between-valve.at(valve, default: none) != S { return none }
    let target = F.between-target.at(valve)
    // Of two flows from other stocks only one is the link, as in `before`.
    if F.inflow.at(target, default: none) == valve and not placed-by-user(target) { target }
  }
  // The chain around a stock.  In a closed loop that stock is the first.
  let chain-of(S) = {
    let (first, seen) = (S, (S,))
    let previous = before(first)
    while previous != none {
      if previous in seen { first = S; break }
      seen.push(previous)
      first = previous
      previous = before(first)
    }
    let chain = (first,)
    let next = after(first)
    while next != none and next not in chain {
      chain.push(next)
      next = after(next)
    }
    chain
  }
  // The flow that closes a chain into a loop runs back from the last
  // stock to the first: its valve goes on the row above the chain.
  let closing(chain) = {
    let valve = F.outflow.at(chain.last(), default: none)
    if valve != none and chain.len() >= 2 and F.between-valve.at(valve, default: none) == chain.last() and F.between-target.at(valve) == chain.first() { valve }
  }
  let chains = ()
  for name in names {
    if type-of(name) == "stock" and not placed-by-user(name) and not chains.any(chain => name in chain) {
      chains.push(chain-of(name))
    }
  }
  let returning = ()
  // The stocks in the middle: the pipe of the flow back runs over them.
  let below-return = ()
  for chain in chains {
    let valve = closing(chain)
    if valve != none {
      returning.push(valve)
      below-return += chain.slice(1, -1)
    }
  }
  // Every other flow between two automatic stocks runs over the row too: a
  // second flow from or to another stock.
  let chain-with(S) = chains.position(chain => S in chain)
  let links = names.map(name => (name, unnamed(name))).flatten().filter(valve => valve in F.between-valve)
  let arches = links.filter(valve => {
    let (source, target) = (F.between-valve.at(valve), F.between-target.at(valve))
    (valve not in returning and chain-with(source) != none and chain-with(target) != none
      and (F.outflow.at(source) != valve or F.inflow.at(target) != valve))
  })
  returning += arches
  // And so does, between fixed stocks on one row, the flow to a stock on the
  // left, or one that is not beside both stocks.
  let fixed-returns = ()
  for valve in links {
    let (source, target) = (F.between-valve.at(valve), F.between-target.at(valve))
    if not placed-by-user(source) or not placed-by-user(target) { continue }
    let ((x1, y1), (x2, y2)) = (m.spots.at(source), m.spots.at(target))
    if y1 == y2 and (x1 > x2 or (x1 < x2 and (F.outflow.at(source) != valve or F.inflow.at(target) != valve))) {
      if valve not in returning { returning.push(valve) }
      fixed-returns.push(valve)
      below-return += names.filter(name => type-of(name) == "stock" and placed-by-user(name) and {
        let (x, y) = m.spots.at(name)
        y == y1 and x > calc.min(x1, x2) and x < calc.max(x1, x2)
      })
    }
  }
  // Chains with such a flow between them stand together on one row, a source
  // before its target when that is possible.
  let ends(valve) = (chain-with(F.between-valve.at(valve)), chain-with(F.between-target.at(valve)))
  let group-of = range(chains.len())
  for valve in arches {
    let (a, b) = ends(valve).map(i => group-of.at(i))
    group-of = group-of.map(g => if g == b { a } else { g })
  }
  let groups = group-of.dedup().map(id => {
    let own = arches.filter(valve => group-of.at(ends(valve).first()) == id)
    let left = range(chains.len()).filter(i => group-of.at(i) == id)
    let order = ()
    while left != () {
      let ready = left.find(i => own.all(valve => {
        let (a, b) = ends(valve)
        b != i or a == i or a not in left
      }))
      let next = if ready == none { left.first() } else { ready }
      order.push(chains.at(next))
      left = left.filter(i => i != next)
    }
    (chains: order, arches: own)
  })

  // The valves around each stock: left, right and above, the last
  // with its row, 1 above the stock, or 2 when the pipe of a flow back
  // runs over the stock.  A flow back leaves its side free, so the second
  // flow can stand there.
  let around = (:)
  for S in names.filter(name => type-of(name) == "stock") {
    let (sv, so) = (S + ":sv", S + ":so")
    let of(map) = map.at(S, default: none)
    let (left, right) = (of(F.inflow), of(F.outflow))
    let (up-in, up-out) = (of(F.second-in), of(F.second-out))
    if S in F.phantom-valve and up-in != sv { left = sv }
    if left in returning { (left, up-in) = (up-in, none) }
    if S in F.phantom-outvalve and up-out != so { right = so }
    if right in returning { (right, up-out) = (up-out, none) }
    let row = if S in below-return { 2 } else { 1 }
    // A variable with a fixed position is its own valve in the style
    // tight, and stays where it is.
    let above = (up-in, up-out).find(id => id != none and (keep or id not in vars or not placed-by-user(id)))
    if above != none and placed-by-user(S) {
      // Above a fixed stock only where the cells are free.
      let (x, y) = m.spots.at(S)
      if cells-at((x, y + row)).any(c => c in m.occupied) { above = none } else {
        m = reserve(m, (x, y + row), S + ":free")
        if row == 2 { m = reserve(m, (x, y + 1), S + ":up") }
      }
    }
    // No place for the second flow: it is left out.
    if up-in == sv and above != sv { let _ = F.phantom-valve.remove(S) }
    if up-out == so and above != so { let _ = F.phantom-outvalve.remove(S) }
    around.insert(S, (left: left, right: right, above: above, row: row))
  }

  // Does stock S have to place this inflow or outflow valve?  A shared
  // one goes with the first stock it feeds, or the last that it drains.
  let owns(valve, S, one, other) = {
    let of(map) = map.at(valve, default: none)
    no-name(valve) or of(one) == S or of(other) == S or (of(one) == none and of(other) == none)
  }
  let owns-in(valve, S) = owns(valve, S, F.valve-for, F.between-target)
  let owns-out(valve, S) = owns(valve, S, F.outvalve-for, F.between-valve)
  let put-above(m, S) = {
    let (above, row, ..) = around.at(S)
    if above == none { return m }
    let (x, y) = m.spots.at(S)
    m = put(m, valve-id(above), (x, y + row))
    m.above.insert(above, S)
    if row == 2 {
      m.crossings.insert(S, (x, y + 1))
      m = occupy(m, (x, y + 1), S + ":up")
    }
    m
  }
  // How many rows above it a chain needs for itself.
  let rows-above(chain) = calc.max(
    if closing(chain) != none { 1 } else { 0 },
    ..chain.map(S => if around.at(S).above != none { around.at(S).row } else { 0 }),
  )

  // How many columns a chain takes: its stocks, the valves between them,
  // and a valve at either end.
  let chain-width(m, chain) = {
    let (first, last) = (chain.first(), chain.last())
    let width = 2 * chain.len() - 1
    let unplaced(valve) = valve-id(valve) not in m.spots
    let left = around.at(first).left
    if left != none and unplaced(left) and owns-in(left, first) { width += 1 }
    let right = around.at(last).right
    if right != none and right not in F.between-valve and unplaced(right) and owns-out(right, last) { width += 1 }
    width
  }

  // The next cell on row 0.  A chain that is tried as one block (strict)
  // must find every cell free.
  let take(m, strict) = {
    if strict {
      if cell(m.cursor, 0) in m.occupied { m.free = false }
    } else {
      while cell(m.cursor, 0) in m.occupied { m.cursor += 1 }
    }
    m
  }
  let place-next(m, id, strict) = {
    m = take(m, strict)
    m = put(m, id, (m.cursor, 0))
    m.cursor += 1
    m
  }
  let place-stock(m, S, strict) = {
    let (left, right, above, row) = around.at(S)
    if left != none and valve-id(left) not in m.spots and owns-in(left, S) { m = place-next(m, valve-id(left), strict) }
    m = place-next(m, S, strict)
    if above != none {
      if range(1, row + 1).any(y => cell(m.cursor - 1, y) in m.occupied) { m.free = false }
      m = put-above(m, S)
    }
    if right != none and valve-id(right) not in m.spots and owns-out(right, S) { m = place-next(m, valve-id(right), strict) }
    m
  }
  // The return flow of a closed chain between columns lo and hi: its
  // valve in the middle of the row above.  The pipe claims the other
  // cells between the two stocks.
  let place-return(m, valve, lo, hi, y) = {
    let (lo, hi) = (calc.min(lo, hi), calc.max(lo, hi))
    // Not where the pipe to or from a valve above crosses.
    let crossed(x) = m.occupied.at(cell(x, y + 1), default: "").ends-with(":up")
    let half = calc.floor((lo + hi) / 2)
    let free = range(0, calc.floor(hi - lo) + 1).map(d => (half - d, half + d)).flatten().find(x => x > lo and x < hi and not crossed(x))
    let middle = if free == none { half } else { free }
    if valve-id(valve) not in m.spots { m = put(m, valve-id(valve), (middle, y + 1)) }
    let (lo, hi) = (lo + 1, hi - 1)
    m.returns.insert(valve, (lo: lo, hi: hi, y: y + 1))
    let x = lo
    while x <= hi {
      if x != middle { m = reserve(m, (x, y + 1), valve + ":rv") }
      x += 1
    }
    m
  }

  // Open ends: an inflow from outside (a cloud or a loose end of pipe),
  // and an outflow to outside.  (in, out), each a list of spots.
  let open-ends(m) = {
    let (ins, outs) = ((), ())
    for S in names {
      if type-of(S) != "stock" or S not in m.spots { continue }
      let (x, y) = m.spots.at(S)
      let fixed = placed-by-user(S)
      // Where valve `id` is, or will be when the stock is a fixed one.
      let spot(id, x) = m.spots.at(id, default: if fixed { (x, y) })
      let (left, right, ..) = around.at(S)
      if left != none and owns-in(left, S) and F.between-target.at(left, default: none) != S {
        ins.push(spot(valve-id(left), x - 1))
      }
      if right != none and right not in F.between-valve and owns-out(right, S) { outs.push(spot(valve-id(right), x + 1)) }
    }
    (ins.filter(e => e != none), outs.filter(e => e != none))
  }
  // An open outflow and an open inflow that face each other need an empty
  // column between their valves, or the two pipes read as one flow.
  let facing(out, into) = {
    let d = into.first() - out.first()
    d > 0 and d < 2 - 1e-9 and calc.abs(into.last() - out.last()) < 0.75
  }
  // Does the chain fit as one block from column x on row 0?
  let fits(m, chain, x) = {
    let (old-ins, old-outs) = open-ends(m)
    m.cursor = x
    m.free = true
    for S in chain { m = place-stock(m, S, true) }
    if not m.free { return false }
    // An arch needs a column between the two stocks for its valve.
    for valve in arches {
      let (a, b) = (F.between-valve, F.between-target).map(map => m.spots.at(map.at(valve), default: none))
      if a != none and b != none and a.last() == b.last() and calc.abs(a.first() - b.first()) < 2 { return false }
    }
    let (ins, outs) = open-ends(m)
    // In such a group the open end of an outflow must not run into the next
    // stock.
    let (x, y) = m.spots.at(chain.first())
    if groups.any(group => group.arches != () and chain in group.chains) and (x - 1, y) in outs { return false }
    not ins.any(i => outs.any(o => (i not in old-ins or o not in old-outs) and facing(o, i)))
  }
  let find-block(m, chain, from) = range(from, from + 1001).find(x => fits(m, chain, x))

  // An arch over the row, for a flow between two placed stocks: the valve in
  // the middle of the first row above them that is free.  `m.rows` is how
  // many rows above the stocks that is, at most.
  let place-arch(m, valve) = {
    let ((x1, y), (x2, _)) = (F.between-valve, F.between-target).map(map => m.spots.at(map.at(valve)))
    let up = 1
    while range(calc.min(x1, x2) + 1, calc.max(x1, x2)).any(x => cell(x, y + up) in m.occupied) { up += 1 }
    m.rows = calc.max(m.rows, up)
    place-return(m, valve, x1, x2, y + up - 1)
  }
  // Place the chains of a group from the cursor on, each as one block:
  // nothing comes between its stocks and valves.
  let place-group(m, group) = {
    for chain in group.chains {
      let x = find-block(m, chain, m.cursor)
      if x != none { m.cursor = x }
      for S in chain { m = place-stock(m, S, false) }
      let back = closing(chain)
      if back != none {
        m = place-return(m, back, m.spots.at(chain.first()).first(), m.spots.at(chain.last()).first(), 0)
      }
    }
    m.rows = 0
    for valve in group.arches { m = place-arch(m, valve) }
    m
  }
  let place-stocks(m, first) = {
    m.cursor = first
    for group in groups {
      let width = group.chains.map(chain => chain-width(m, chain)).sum()
      let rows = calc.max(..group.chains.map(rows-above))
      if group.arches != () {
        // The size follows from placing the group on an empty grid.
        let trial = place-group(m + (occupied: (:), cursor: 0), group)
        width = trial.cursor
        rows = calc.max(rows, trial.rows)
      }
      if wrap and width > columns {
        let stocks = group.chains.join()
        m.warnings.push(
          (if stocks.len() > 1 { "stocks " } else { "stock " }) + stocks.join(", ") + " with " + (if stocks.len() > 1 { "their" } else { "its" }) + " valves needs " + str(width) + " columns, more than gridmaxx (" + str(columns) + "); it stays on one row",
        )
      }
      // A group with a flow over the row starts a row of its own, and leaves
      // the rows above it to those valves; valves above the stocks need
      // that room as well.
      if wrap and m.cursor > 0 {
        let x = find-block(m, group.chains.first(), m.cursor)
        if x == none { x = m.cursor }
        if x + width > columns or group.arches != () or group.chains.any(chain => closing(chain) != none) {
          m = shift-up(m, 0, fixed-names)
          for _ in range(rows) { m = shift-up(m, 1, fixed-names) }
          m.cursor = 0
        }
      }
      m = place-group(m, group)
    }
    m
  }

  // ----- 1. Stocks and valves -----

  // Without wrapping the row of the stocks ends under the last constant.
  let first = 0
  if not wrap and constants != () {
    let width = place-stocks(m, 0).cursor
    first = calc.max(constants.len(), width) - width
  }
  m = place-stocks(m, first)

  // The first row above the stocks.
  let base = 1
  for chain in chains {
    for S in chain { base = calc.max(base, m.spots.at(S).last() + 1) }
  }
  let row-taken = returning.any(valve => valve in m.returns and m.returns.at(valve).y >= base)

  // ----- 2. Auxiliaries and 3. constants, each on their own row -----

  // Fill row y with these variables; a full row moves up, and with it
  // what is above it.  Returns the number of rows as well.
  let fill(m, list, start, y) = {
    let cursor = start
    let rows = 0
    for name in list {
      while cell(cursor, y) in m.occupied { cursor += 1 }
      if wrap and cursor >= columns {
        m = shift-up(m, y, fixed-names, only: list)
        rows += 1
        cursor = 0
        while cell(cursor, y) in m.occupied { cursor += 1 }
      }
      m = put(m, name, (cursor, y))
      rows = calc.max(rows, 1)
      cursor += 1
    }
    (m, rows)
  }
  let start = if wrap { 0 } else { calc.max(0, calc.floor((constants.len() - auxiliaries.len() + 1) / 2)) }
  let rows
  (m, rows) = fill(m, auxiliaries, start, base)
  let above = if auxiliaries != () { base + rows } else if row-taken { base + 1 } else { base }
  (m, rows) = fill(m, constants, 0, above)

  // ----- 4. Around fixed stocks -----

  // The flows over the row between fixed stocks, and one from a stock to a
  // stock on its left when one of them is fixed.
  for valve in links {
    let (source, target) = (F.between-valve.at(valve), F.between-target.at(valve))
    let ((x1, y1), (x2, y2)) = (m.spots.at(source), m.spots.at(target))
    if valve in fixed-returns or (valve not in returning and F.outflow.at(source) == valve and y1 == y2 and x1 > x2) {
      if valve not in returning { returning.push(valve) }
      m = place-return(m, valve, x1, x2, y1)
    }
  }
  // The valves of fixed stocks, beside them.
  for S in names {
    if type-of(S) != "stock" or not placed-by-user(S) { continue }
    let (x, y) = m.spots.at(S)
    let beside(m, id, x) = put(note-overlap(m, (x, y), id), id, (x, y))
    let (left, right, ..) = around.at(S)
    if left != none and valve-id(left) not in m.spots and owns-in(left, S) { m = beside(m, valve-id(left), x - 1) }
    if right != none and valve-id(right) not in m.spots and owns-out(right, S) { m = beside(m, valve-id(right), x + 1) }
    m = put-above(m, S)
  }
  let shown(id) = {
    let parts = id.split(":")
    let what = (sv: "the inflow valve of ", so: "the outflow valve of ", v: "the valve of ", ub: "the outflow valve of ")
    if parts.len() == 1 { id } else { what.at(parts.last()) + parts.first() }
  }
  for (spot, a, b) in m.overlaps {
    m.warnings.push("fixed positions overlap at (" + spot.map(str).join(", ") + "): " + shown(a) + " and " + shown(b))
  }

  // A second flow of which the variable is fixed (tight): straight above
  // its stock it is drawn from above as well.
  if not keep {
    for (S, valve) in F.second-in.pairs() + F.second-out.pairs() {
      if valve not in vars or not placed-by-user(valve) { continue }
      let ((x, y), (vx, vy)) = (m.spots.at(S), m.spots.at(valve))
      if vx == x and vy > y { m.above.insert(valve, S) }
    }
  }

  // Something left of column 0: move the diagram to the right, in whole
  // columns.
  let left = calc.min(0, ..m.spots.values().map(array.first), ..m.returns.values().map(r => r.lo))
  if left < 0 {
    let by = calc.ceil(-left)
    for id in m.spots.keys() { m.spots.at(id).first() += by }
    for id in m.returns.keys() {
      m.returns.at(id).lo += by
      m.returns.at(id).hi += by
    }
    m.occupied = m.occupied.pairs().map(((c, id)) => {
      let (x, y) = c.split(",")
      ((str(int(x.replace("\u{2212}", "-")) + by) + "," + y): id)
    }).join(default: (:))
  }

  // Which of the flows over the row run to the right.
  let forward = returning.filter(valve => (
    m.spots.at(F.between-valve.at(valve)).first() < m.spots.at(F.between-target.at(valve)).first()
  ))

  let roles = (:)
  for name in names {
    let role = if name in F.valve-for { "inflow-valve" } else if name in F.outvalve-for { "outflow-valve" } else if (
      name in F.between-valve
    ) { "between-valve" } else if name in m.spots and type-of(name) != "system" { type-of(name) }
    if role != none { roles.insert(name, role) }
  }
  (spots: m.spots, occupied: m.occupied, returns: m.returns, roles: roles, overlaps: m.overlaps, warnings: m.warnings, flows: F + (above: m.above, forward: forward))
}

// The causal arrows: who needs whose value.  `needs`: target -> the
// variables in its rule; `flows` as `arrange` returns them.  Each arrow is (from, to, bend, valve), with bend
// "none", "left" or "right" and valve whether it goes to a valve.
#let causal-arrows(vars, flows, needs, spots, style: "tight") = {
  let names = vars.keys()
  let F = flows

  // An arrow that would run through something else bends around it.
  let bend((x1, y1), (x2, y2), from, to) = {
    let around(spot) = {
      if spot == none or spot == (x1, y1) or spot == (x2, y2) { return none }
      let (x, y) = spot
      let on-line = (x - x1) * (y2 - y1) == (y - y1) * (x2 - x1)
      let between = x >= calc.min(x1, x2) and x <= calc.max(x1, x2) and y >= calc.min(y1, y2) and y <= calc.max(y1, y2)
      if on-line and between { if 2 * y > y1 + y2 { "right" } else { "left" } }
    }
    let at(id) = around(spots.at(id, default: none))
    for name in names {
      if name in (from, to) { continue }
      let side = at(name)
      if side != none { return side }
    }
    for name in names {
      let own = if name in (from, to) { () } else { (name + ":sv", name + ":so") }
      for id in (name + ":v", name + ":ub") + own {
        let side = at(id)
        if side != none { return side }
      }
    }
    "none"
  }

  // The pipe of a valve above its stock is vertical: an arrow to that valve
  // from the same column bends, to the right of the pipe.
  let beside(id, (x1, y1), (x2, y2)) = if id in F.above and x1 == x2 { if y1 < y2 { "right" } else { "left" } }
  // Is this variable a flow of that stock, drawn as a pipe with a valve?
  let piped(source, stock) = {
    if (F.inflow, F.outflow).any(map => map.at(stock, default: none) == source) { return true }
    if (if style == "tight" { source } else { source + ":v" }) not in spots { return false }
    ((F.valve-for, F.outvalve-for, F.between-valve, F.between-target).any(map => map.at(source, default: none) == stock)
      or (F.extra-targets, F.extra-sources).any(map => stock in map.at(source, default: ())))
  }

  let arrows = ()
  for (target, sources) in names.filter(name => name in needs).map(name => (name, needs.at(name))) {
    if vars.at(target).type == "system" or target not in spots { continue }
    // Already told by a pipe, or drawn to the unnamed valve below.
    let by-pipe = {
      let (into, out) = (F.inflow, F.outflow).map(map => map.at(target, default: none))
      F.phantom-valve.at(target, default: ())
      F.phantom-outvalve.at(target, default: ())
      for id in (into, out) {
        if id != none { F.unnamed-between.at(id, default: ()) }
      }
    }
    let valve = target in F.valve-for or target in F.outvalve-for or target in F.between-valve
    for source in sources {
      if vars.at(source).type == "system" or source not in spots or source in by-pipe or piped(source, target) { continue }
      let side = if style == "tight" { beside(target, spots.at(source), spots.at(target)) }
      if side == none { side = bend(spots.at(source), spots.at(target), source, target) }
      // A stock and its own valve, side by side: a straight arrow would
      // disappear behind the pipe.
      let of(map) = map.at(target, default: none)
      if side == "none" and style == "tight" and vars.at(source).type == "stock" and valve and spots.at(source).last() == spots.at(target).last() and source in (F.valve-for, F.outvalve-for, F.between-valve, F.between-target).map(of) {
        side = "right"
      }
      // Nor along the start of an arch to the right.
      if side == "none" and style == "tight" and target in F.forward and of(F.between-valve) == source and spots.at(target).first() - spots.at(source).first() <= 1 {
        side = "right"
      }
      arrows.push((from: source, to: target, bend: side, valve: valve))
    }
  }

  // Arrows to a valve that is no variable of its own.  On one row they
  // bend, or they would run along the pipe.
  let to-valve(source, id) = {
    if source not in spots or id not in spots { return () }
    let (from, to) = (spots.at(source), spots.at(id))
    let side = beside(id, from, to)
    if side == none { side = if from.last() == to.last() and id not in F.above { "left" } else { bend(from, to, source, none) } }
    ((from: source, to: id, bend: side, valve: true),)
  }
  for name in names {
    for source in F.phantom-valve.at(name, default: ()) { arrows += to-valve(source, name + ":sv") }
    for source in F.phantom-outvalve.at(name, default: ()) { arrows += to-valve(source, name + ":so") }
    for source in F.unnamed-between.at(name + ":ub", default: ()) { arrows += to-valve(source, name + ":ub") }
    if name + ":v" in spots {
      let side = beside(name, spots.at(name), spots.at(name + ":v"))
      if side == none { side = bend(spots.at(name), spots.at(name + ":v"), name, none) }
      arrows.push((from: name, to: name + ":v", bend: side, valve: true))
    }
  }
  arrows
}
