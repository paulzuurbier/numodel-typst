// The graphical model of Coach: XML with an object for every variable,
// flow and arrow.  Coach makes the text model from it.
//
// Coach multiplies the flows of a stock by dt itself, so a rule
// X := X + a*dt - b*dt becomes a stock with the flows a and b.

#import "../../numodel/src/expr.typ": bare, variables-of
#import "../../numodel/src/flow.typ": classify, unnamed
#import "../../numodel/src/layout.typ": arrange, cells-at
#import "../../numodel/src/model.typ": warn
#import "../../numodel/src/number.typ": decimal
#import "../../numodel/src/plaintext.typ": plain, plain-unit
#import "../../numodel/src/rk4.typ": flow-terms
#import "../../numodel-plot/src/number.typ": ascii

// A number with a decimal comma, in at most 12 digits: 0,05 and 6,02e+23.
#let number-text(x) = {
  if x == 0 { return "0" }
  let (negative, digits, exponent) = decimal(x)
  if negative { "-" }
  let digits = digits + "0" * calc.max(0, if exponent < 15 { exponent + 1 - digits.len() } else { 0 })
  if exponent < -4 or exponent >= 15 or (exponent >= 12 and digits.len() > exponent + 1) {
    let size = ascii(calc.abs(exponent))
    digits.first()
    if digits.len() > 1 { "," + digits.slice(1) }
    "e" + if exponent < 0 { "-" } else { "+" } + "0" * (2 - size.len()) + size
  } else if exponent < 0 { "0," + "0" * (-exponent - 1) + digits } else {
    digits.slice(0, exponent + 1)
    if digits.len() > exponent + 1 { "," + digits.slice(exponent + 1) }
  }
}

#let escaped(s) = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
#let pixel(x) = ascii(calc.floor(x + 0.5))
#let tag(name, value) = "<" + name + ">" + value + "</" + name + ">"
#let point(x, y) = ("<ctrlpoint>", "  " + tag("x", pixel(x)), "  " + tag("y", pixel(y)), "</ctrlpoint>")

// One object, with its fields in the order in which Coach writes them.
#let object-xml(o) = {
  let get(key, default) = o.at(key, default: default)
  let (condition, yes, no) = get("condition", (none, "", ""))
  let init = get("init", none)
  let (x, y) = get("written-at", o.at)
  let fields = (
    tag("label", escaped(o.label)),
    tag("color", get("color", "16711680")),
    tag("x", pixel(x)),
    tag("y", pixel(y)),
    "<font>Segoe UI</font>",
    "<fontsize>12</fontsize>",
    tag("unit", escaped(get("unit", ""))),
    "<description></description>",
    tag("decimals", str(get("decimals", 2))),
    tag("showdisplay", repr(get("showdisplay", true))),
    tag("showlabel", repr(get("showlabel", true))),
    "<labelpos>south</labelpos>",
    tag("usecondition", repr(condition != none)),
    tag("condition", escaped(if condition == none { "" } else { condition })),
    tag("conditiontrue", escaped(yes)),
    tag("conditionfalse", escaped(no)),
    tag("useinit", repr(init != none)),
    tag("expr", escaped(get("expr", ""))),
    tag("initexpr", escaped(if init == none { "" } else { init })),
    "<fontbold>false</fontbold>",
    "<fontitalic>false</fontitalic>",
    "<fontunderline>false</fontunderline>",
    "<fontstrikeout>false</fontstrikeout>",
    "<fontcolor>16711680</fontcolor>",
    "<conobject></conobject>",
    tag("minvalue", get("min", "0")),
    tag("maxvalue", get("max", "10")),
    "<easydisplay>true</easydisplay>",
    "<scientificnotation>false</scientificnotation>",
    ..get("extra", ()),
  )
  let start = if o.kind == "Aux" { "<Aux locked=\"false\" external_var=\"\" external_indvar=\"\" external_table=\"\">" } else {
    "<" + o.kind + " locked=\"false\">"
  }
  ("  <modelobject>", "    " + start, ..fields.map(f => "      " + f), "    </" + o.kind + ">", "  </modelobject>")
}

// Where the line from the middle of an object to a point leaves it: a
// stock is a rectangle of 42 by 26, a valve a small circle.
#let edge(o, (tx, ty)) = {
  let (x, y) = o.at
  let (dx, dy) = (tx - x, ty - y)
  let d = calc.sqrt(dx * dx + dy * dy)
  if d == 0 { return o.at }
  let f = if o.kind == "State" {
    calc.min(21 / calc.max(calc.abs(dx), 1e-9), 13 / calc.max(calc.abs(dy), 1e-9))
  } else if o.kind == "Flow" { 6 / d } else { 11 / d }
  (x + dx * f, y + dy * f)
}

// `ranges` has the range of the axis of a variable, or none; `names` are
// its names in Coach and `w` the words.  Returns (xml, problems): with
// problems the model cannot be drawn.
#let graphic-xml(data, names, ranges, w, style: "edu", open: true) = {
  let vars = data.vars
  let note(..message) = warn("Coach, model ", data.name, ": ", ..message)
  let of(tree) = plain(tree, w, names, data.settings.angles == "degrees")
  let has-start(n) = vars.at(n).value != none
  let start-refs(n) = if vars.at(n).start-tree != none { variables-of(vars.at(n).start-tree) } else { () }
  let start-text(n) = {
    let v = vars.at(n)
    if v.start-tree != none { of(v.start-tree) } else if v.typed != none { of((k: "num", s: v.typed)) } else { "0" }
  }
  let problems = ()

  // ----- What everything is -----

  let rules = (:)
  let stop = none
  for row in data.program {
    if row.kind == "rule" {
      if row.target in rules { problems.push(names.at(row.target) + " has more than one rule") }
      let inner = bare(row.tree)
      rules.insert(row.target, row + if inner.k == "tern" { (tree: inner) })
    } else if row.kind == "stop" { stop = row } else { note("a row of text is left out of the graphical model") }
  }
  let refs-of(n) = variables-of(rules.at(n).tree)
  let conditional(n) = rules.at(n).tree.k == "tern"

  // The time: t := t + dt.
  let (time, dt) = (none, none)
  for (n, row) in rules {
    if time != none or conditional(n) or vars.at(n).type != "system" { continue }
    for other in refs-of(n) {
      let rates = flow-terms(row.tree, n, other).at("rates", default: ())
      if other != n and time == none and rates.len() == 1 and rates.first().sign == 1 and of(rates.first().tree) == "1" { (time, dt) = (n, other) }
    }
  }
  if time == none { return (none, ("there is no rule t := t + dt for a variable of type system",)) }

  // A stock has a rule with flows, an auxiliary another rule, a constant
  // none.  The type in the model does not matter.
  let kinds = (:)
  let rates-of = (:)
  for n in vars.keys().filter(n => n not in (time, dt)) {
    if n not in rules { kinds.insert(n, "Constant") } else if conditional(n) {
      if dt in refs-of(n) { problems.push("the conditional rule for " + names.at(n) + " uses " + names.at(dt)) }
      kinds.insert(n, "Aux")
    } else {
      let found = flow-terms(rules.at(n).tree, n, dt)
      let rates = found.at("rates", default: ())
      if rates != () {
        kinds.insert(n, "State")
        rates-of.insert(n, rates.map(((sign, tree)) => (sign: sign, expr: of(tree), refs: variables-of(tree))))
      } else {
        if n in refs-of(n) {
          problems.push("the rule for " + names.at(n) + " uses " + names.at(n) + " itself, but is not the rule of a stock: " + (
            self: names.at(n) + " must be a term of its own, once and with a plus sign",
            dt: "a term has " + names.at(dt) + " more than once or below a line",
            nodt: "a term has no factor " + names.at(dt),
          ).at(found.at("why", default: ""), default: "there is no flow"))
        }
        kinds.insert(n, "Aux")
      }
    }
  }
  if problems != () { return (none, problems) }

  // ----- Flows -----

  // A term that leaves one stock and enters another is one flow.
  let flows = ()
  let pending = ()
  for (n, rates) in rates-of {
    for rate in rates {
      let hit = pending.position(f => f.expr == rate.expr and f.sign == -rate.sign and f.stock != n)
      if hit == none { pending.push(rate + (stock: n)) } else {
        let f = pending.remove(hit)
        let (from, to) = if f.sign < 0 { (f.stock, n) } else { (n, f.stock) }
        flows.push((from: from, to: to, expr: rate.expr, refs: rate.refs, var: none))
      }
    }
  }
  for f in pending {
    flows.push((from: if f.sign < 0 { f.stock }, to: if f.sign > 0 { f.stock }, expr: f.expr, refs: f.refs, var: none))
  }

  // tight: a flow that is one variable, used nowhere else, is that
  // variable, with its name and formula.
  let tight = style == "tight"
  let absorbed = ()
  if tight {
    let all = (
      rules.keys().filter(n => n != time).map(refs-of) + vars.keys().filter(has-start).map(start-refs)
        + if stop != none { (variables-of(stop.tree),) }
    ).flatten()
    flows = flows.map(f => {
      if f.refs.len() != 1 { return f }
      let n = f.refs.first()
      let stocks = (f.from, f.to).filter(s => s != none).len()
      if names.at(n) != f.expr or all.filter(x => x == n).len() != stocks { return f }
      let kind = kinds.at(n, default: none)
      if kind == "Aux" and not has-start(n) {
        let tree = rules.at(n).tree
        let formula = if conditional(n) { (expr: "", condition: (tree.c, tree.a, tree.b).map(of)) } else { (expr: of(tree)) }
        f + (var: n, refs: refs-of(n)) + formula
      } else if kind == "Constant" and has-start(n) { f + (var: n, refs: start-refs(n), expr: start-text(n)) } else { f }
    })
    absorbed = flows.map(f => f.var).filter(n => n != none)
  }

  // ----- Places: those of the graphic model, in pixels -----

  let rows = data.program.filter(row => row.kind == "rule").map(row => (row.target, row.tokens))
  let layout = arrange(
    vars.pairs().map(((name, v)) => ((name): (type: v.type, x: v.gridx, y: v.gridy))).join(default: (:)),
    classify(vars, rows), style: style,
  )
  let spots = layout.spots
  // The graphic model has one valve on each side of a stock; a variable
  // that has no place there for that reason gets one on a row at the top.
  let homeless = kinds.keys().filter(n => n not in absorbed and n not in spots)
  let highest = calc.max(0, ..spots.pairs().filter(((id, _)) => not id.ends-with(regex(":s[vo]"))).map(((_, spot)) => spot.last()))
  if homeless != () { highest += 1 }
  for (i, n) in homeless.enumerate() { spots.insert(n, (i, highest)) }
  let place((x, y)) = (90 + x * 110, 80 + (highest - y) * 90)
  let is-valve(n) = layout.roles.at(n, default: "").ends-with("valve")

  // ----- Objects -----

  let objects = ()
  let index = (:) // variable -> its place in `objects`
  let blank-rule(n) = open and n in rules and rules.at(n).blank
  let blank-start(n) = open and vars.at(n).blank
  let base(n) = {
    let v = vars.at(n)
    let (low, high) = if ranges.at(n) == none { ("0", "10") } else { ranges.at(n).map(number-text) }
    (var: n, label: names.at(n), unit: plain-unit(v.atoms), decimals: if v.decimals == none { 2 } else { v.decimals }, min: low, max: high)
  }
  index.insert(time, 0)
  objects.push(base(time) + (
    kind: "Independent", at: (20, 20), expr: start-text(time), showdisplay: false, extra: ("<placed>false</placed>",),
  ))

  // dt is there only when something else than the flows needs it.
  let needs-dt = (
    (if stop != none { variables-of(stop.tree) } else { () })
      + rules.keys().filter(n => n != time and kinds.at(n, default: "") != "State").map(refs-of)
      + vars.keys().filter(has-start).map(start-refs) + flows.map(f => f.refs)
  ).flatten()
  if dt in needs-dt {
    index.insert(dt, objects.len())
    objects.push(base(dt) + (kind: "Constant", at: (20, 60), expr: start-text(dt)))
  }

  for (n, kind) in kinds {
    if n in absorbed { continue }
    let spot = spots.at(n)
    let (x, y) = place(spot)
    // tight: a variable that is drawn as a valve but is an object of its
    // own here goes to the row above, or half a row when that is taken.
    if tight and is-valve(n) and n not in homeless {
      y -= if cells-at((spot.first(), spot.last() + 1)).any(c => c in layout.occupied) { 45 } else { 90 }
    }
    let o = base(n) + (kind: kind, at: (x, y))
    if kind != "Aux" {
      o.expr = if blank-start(n) { "" } else { start-text(n) }
      if not has-start(n) { note(names.at(n), " has no start value; it is 0 in Coach") }
    } else {
      let tree = rules.at(n).tree
      if conditional(n) { o.condition = if blank-rule(n) { ("", "", "") } else { (tree.c, tree.a, tree.b).map(of) } } else {
        o.expr = if blank-rule(n) { "" } else { of(tree) }
      }
      if has-start(n) { o.init = if blank-start(n) { "" } else { start-text(n) } }
    }
    index.insert(n, objects.len())
    objects.push(o)
  }

  // ----- The flows with their valves -----

  let beside = (:) // stock and side -> the number of flows there
  for (k, f) in flows.enumerate() {
    let o = if f.var == none {
      (label: "Stroom_" + str(k + 1), showlabel: false, expr: f.expr)
    } else {
      base(f.var) + (expr: f.expr) + if "condition" in f { (condition: f.condition) }
    }
    if f.var != none and (if kinds.at(f.var) == "Constant" { blank-start(f.var) } else { blank-rule(f.var) }) {
      o.expr = ""
      if "condition" in o { o.condition = ("", "", "") }
    }
    if (f.from, f.to).any(s => s != none and blank-rule(s)) { o.expr = "" }
    let (a, b) = (f.from, f.to).map(s => if s != none { objects.at(index.at(s)) })
    let ((ax, ay), (bx, by)) = (a, b).map(s => if s != none { s.at } else { (0, 0) })
    let side = if b != none { f.to + ":in" } else { f.from + ":out" }
    let down = 30 * beside.at(side, default: 0)
    beside.insert(side, beside.at(side, default: 0) + 1)
    // The place of the valve in the graphic model.  Without a variable of its
    // own the flow is a valve between these two stocks, or above the stock.
    let named = if f.var != none { f.var } else if f.refs.len() == 1 { f.refs.first() }
    let F = layout.flows
    let lists(map, stock) = stock in map and map.at(stock).sorted() == f.refs.filter(n => n != dt).sorted()
    let own = if a != none and b != none {
      if named == none and F.between-target.at(unnamed(f.from), default: none) == f.to { unnamed(f.from) }
    } else if b != none {
      if f.to + ":sv" in F.above and lists(F.phantom-valve, f.to) { f.to + ":sv" }
    } else if f.from + ":so" in F.above and lists(F.phantom-outvalve, f.from) { f.from + ":so" }
    let id = if own != none { own } else { named }
    let above = id != none and (a == none or b == none) and id in F.above
    // Over the row above, back to a stock on the left or on to one further to
    // the right.
    let over = a != none and b != none and ay == by and (ax > bx or (id != none and id in layout.returns))
    let valve = if named == none { none } else if tight { if is-valve(named) { named } } else { named + ":v" }
    let (x, y) = if valve != none and valve in layout.spots { place(spots.at(valve)) } else if own != none { place(spots.at(own)) } else if over { ((ax + bx) / 2, ay - 60) } else if a != none and b != none {
      ((ax + bx) / 2, (ay + by) / 2 + down)
    } else if b != none { (bx - 110, by + down) } else { (ax + 110, ay + down) }
    // Not on the valve of another flow.
    while objects.any(o => o.kind == "Flow" and o.at == (x, y)) { y += 30 }
    let start = if a != none { edge(a, (x, y)) } else { (x - 40, y) }
    let end = if b != none { edge(b, (x, y)) } else { (x + 40, y) }
    // With the valve above the stock the open end is above the valve.
    if above and a == none { start = (x, y - 40) }
    if above and b == none { end = (x, y - 40) }
    if over {
      // From one inner top corner to the other; x and y are halfway.
      let to = if ax > bx { -1 } else { 1 }
      (start, end) = ((ax + to * 21, ay - 13), (bx - to * 21, by - 13))
      o.written-at = ((start.first() + end.first()) / 2, (start.last() + end.last()) / 2)
    }
    let label(o) = if o == none { "" } else { escaped(o.label) }
    o += (
      kind: "Flow", var: f.var, at: (x, y), refs: f.refs,
      // An arrow from a stock to its own valve goes along the pipe.
      ends: if over { () } else { (f.from, f.to).filter(s => s != none) },
      extra: (
        tag("fig1", label(a)), tag("fig1x", pixel(start.first())), tag("fig1y", pixel(start.last())),
        tag("fig2", label(b)), tag("fig2x", pixel(end.first())), tag("fig2y", pixel(end.last())),
        "<FlowType>0</FlowType>",
        // Its two corners; without them Coach draws a straight line.
        ..if over { point(start.first(), y) + point(end.first(), y) },
        tag("flowctrlx", pixel(x)), tag("flowctrly", pixel(y)),
      ),
    )
    if f.var != none { index.insert(f.var, objects.len()) }
    objects.push(o)
  }

  // ----- Arrows: from every variable in a formula to that object -----

  // A straight arrow would come close to another object.
  let blocked(i, j) = {
    let (from, to) = (objects.at(i), objects.at(j))
    if from.var != none and from.var in to.at("ends", default: ()) { return true }
    let ((ax, ay), (bx, by)) = (from.at, to.at)
    let (lx, ly) = (bx - ax, by - ay)
    let square = lx * lx + ly * ly
    if square == 0 { return false }
    objects.enumerate().any(((k, o)) => {
      if k in (i, j) { return false }
      let (x, y) = o.at
      let t = ((x - ax) * lx + (y - ay) * ly) / square
      let (qx, qy) = (ax + t * lx - x, ay + t * ly - y)
      t > 0.05 and t < 0.95 and qx * qx + qy * qy < 18 * 18
    })
  }
  let arrows = ()
  for (j, o) in objects.enumerate() {
    let refs = if o.kind == "Flow" { o.refs } else if o.var != time {
      if kinds.at(o.var, default: "") == "Aux" { refs-of(o.var) } + if has-start(o.var) { start-refs(o.var) }
    }
    if refs == none { continue }
    for n in refs.dedup().sorted() {
      let i = index.at(n, default: none)
      if i in (none, j) or n == o.var { continue }
      let from = objects.at(i)
      let ((ax, ay), (bx, by)) = (from.at, o.at)
      let (lx, ly) = (bx - ax, by - ay)
      // Then it is bent: upwards, or to the left.
      let (ox, oy) = (0, 0)
      if blocked(i, j) {
        let l = calc.sqrt(lx * lx + ly * ly)
        (ox, oy) = (ly / l * 45, -lx / l * 45)
        if oy > 0 or (oy == 0 and ox > 0) { (ox, oy) = (-ox, -oy) }
      }
      let (c1, c2) = (1, 2).map(k => (ax + k * lx / 3 + ox, ay + k * ly / 3 + oy))
      let ((x1, y1), (x2, y2)) = (edge(from, c1), edge(o, c2))
      if ox == 0 and oy == 0 { (c1, c2) = (1, 2).map(k => (x1 + k * (x2 - x1) / 3, y1 + k * (y2 - y1) / 3)) }
      arrows.push((
        kind: "Relation", label: "Relatie_" + str(arrows.len() + 1), color: "255", showlabel: false,
        at: ((x1 + x2) / 2 + 0.75 * ox, (y1 + y2) / 2 + 0.75 * oy),
        extra: (
          tag("fig1", escaped(from.label)), tag("fig1x", pixel(x1)), tag("fig1y", pixel(y1)),
          tag("fig2", escaped(o.label)), tag("fig2x", pixel(x2)), tag("fig2y", pixel(y2)),
          ..point(..c1), ..point(..c2),
        ),
      ))
    }
  }

  // ----- The settings of the model -----

  let (from, step) = (vars.at(time).value, vars.at(dt).value)
  if from == none { from = 0 }
  if step == none { step = 1 }
  let rk4 = data.settings.method == "rk4"
  let lines = (
    "<model rowindex=\"1\" xmlversion=\"7.1\">",
    "  " + tag("start", number-text(from)),
    "  " + tag("stop", number-text(from + step * data.settings.maxiter)),
    "  " + tag("step", number-text(step)),
    "  " + tag("method", if rk4 { "RK4" } else { "Euler" }),
    "  " + tag("notation", if rk4 { "differential" } else { "difference" }),
    "  " + tag("usestopcondition", repr(stop != none)),
    "  " + tag("stopcondition", if stop != none and not (open and stop.blank) { escaped(of(stop.tree)) }),
    "  <savedataevery>1</savedataevery>",
    "  <autocreaterelations>false</autocreaterelations>",
    ..(objects + arrows).map(object-xml).flatten(),
    "</model>",
    "",
  )
  (lines.join("\r\n"), ())
}
