// Models: the declarations (\mvar, \mrule, \mstop, ...) and what
// \newmodelprefix and \copymodel make of them.
//
// A declaration is a one-element array, so that a model can be a list of
// arguments as well as a code block with one declaration per line.

#import "../../numodel-plot/src/unit.typ": parse-number, parse-unit
#import "engine.typ": code, euler-source, rk4-source, run
#import "expr.typ": bare, fail, parse, reserved, tokenize
#import "number.typ": ascii, clean
#import "rk4.typ": analyse
#import "words.typ": types

// A warning in the output of the compiler.  Typst has none for packages;
// a font that does not exist gives one, with its name.
#let warn(..message) = {
  let _ = text(font: "numodel: " + message.pos().join())[]
}

#let blank-value(x) = x in (none, "", [])
// A symbol: content, or a string that is read as maths.
#let symbol-content(symbol) = if type(symbol) == str {
  eval(symbol, mode: "math", scope: (dt: $d t$.body))
} else { [#symbol] }

// ----- Declarations -----

/// A variable: name in the rules, symbol, start value, unit, significant
/// figures and type ("stock", "aux", "constant" or "system").
///   mvar("V", $v$, 0, "m/s", 3, "stock")
/// The start value is a number, a string with a number ("0.50" keeps its
/// zero when start-format is "input") or an expression with variables
/// declared before ("0.5 * M * V^2"), or none for no start value.
#let mvar(
  name, symbol, start, unit, digits, type,
  gridx: none, // place in the graphic model; none is automatic
  gridy: none,
  decimals: none, // instead of the significant figures
  blank: false, // for the student to fill in
  alias: none, // instead of the whole start value, or a part of it
  aliasleft: none,
  aliasright: none,
  start-format: auto,
  flowarrow-cloud-tip: auto,
) = ((
  kind: "mvar", name: name, symbol: symbol, start: start, unit: unit, digits: digits, type: type,
  gridx: gridx, gridy: gridy, decimals: decimals, blank: blank,
  alias: alias, aliasleft: aliasleft, aliasright: aliasright,
  start-format: start-format, cloud: flowarrow-cloud-tip,
),)

/// A rule, target := expression, in the syntax of \fpeval:
///   mrule("V", "V + G * Dt")
///   mrule("K", "H < 600 ? Kpar : 0.24", multiline: true)
/// It comes before the stop condition, or where before/after put it: at
/// the rule for that variable.
#let mrule(
  target, expression,
  multiline: false, // IF, THEN, ELSE and ENDIF each on a row (\mrule*)
  before: none,
  after: none,
  replace: false, // the one rule there is for this target
  blank: false,
  alias: none, // instead of the whole row, or a part of it
  aliasleft: none,
  aliasright: none,
) = ((
  kind: "rule", target: target, source: expression, multiline: multiline,
  before: before, after: after, replace: replace, blank: blank,
  alias: alias, aliasleft: aliasleft, aliasright: aliasright,
),)

/// A row of text in the text model; it is not computed.
#let mruletext(body, before: none, after: none) = ((
  kind: "text", body: body, before: before, after: after, replace: false,
),)

/// The condition that ends the computation: mstop("Y <= 0").
#let mstop(condition, blank: false, alias: none) = ((
  kind: "stop", source: condition, blank: blank, alias: alias,
),)

/// Remove every rule for a variable, in a copy of a model.
#let mremoverule(target) = ((kind: "remove", target: target),)

/// A text that goes with the model; see modelinstructiontext.
#let modelinstruction(body) = ((kind: "instruction", body: body),)

// ----- From declarations to a model -----

// The program after one more declaration.
#let rule-of(program, target) = program.position(row => row.kind == "rule" and row.target == target)
#let place(program, item, model) = {
  let find(target, verb) = {
    let at = rule-of(program, target)
    if at == none { fail(model, " has no rule for ", target, " to ", verb) }
    at
  }
  if item.kind == "remove" {
    let _ = find(item.target, "remove")
    return program.filter(row => row.kind != "rule" or row.target != item.target)
  }
  if item.kind == "blank" {
    let _ = find(item.target, "leave blank")
    return program.map(row => if row.kind == "rule" and row.target == item.target { row + (blank: true) } else { row })
  }
  let stop = program.position(row => row.kind == "stop")
  if item.kind == "stop" {
    if stop == none { program.push(item) } else { program.at(stop) = item }
    return program
  }
  let in-place = item.before == none and item.after == none
  if item.replace {
    let at = find(item.target, "replace")
    if program.filter(row => row.kind == "rule" and row.target == item.target).len() > 1 {
      fail(model, " has several rules for ", item.target, "; replace needs exactly one. Take them out with mremoverule and add the new one")
    }
    if in-place {
      program.at(at) = item
      return program
    }
    let _ = program.remove(at)
  }
  let at = if item.before != none { rule-of(program, item.before) } else if item.after != none {
    let at = rule-of(program, item.after)
    if at != none { at + 1 }
  } else if stop != none { stop } else { program.len() }
  if at == none {
    let (word, target) = if item.before != none { ("before", item.before) } else { ("after", item.after) }
    fail(model, " has no rule for ", target, " to place a rule ", word)
  }
  program.insert(at, item)
  program
}

// The start value of a variable: (value or none, as typed or none, the
// tree of an expression or none).
#let start-of(item, known, where) = {
  let start = item.start
  if blank-value(start) { return (none, none, none) }
  if type(start) in (int, float) { return (float(start), ascii(start), none) }
  if type(start) == decimal { return (float(start), ascii(str(start)), none) }
  if type(start) != str { fail(where, ": write the start value as a number or a string, not as ", str(type(start))) }
  let number = parse-number(start)
  if number != none and number.comparator + number.unc == "" {
    return (float(ascii(start).replace(regex("\s"), "").replace(",", ".")), start, none)
  }
  // An expression with variables that have been declared.
  let tree = parse(tokenize(start, known.keys(), where), start, where)
  let source = euler-source(("result",) + known.keys(), (("result", tree),), (k: "num", s: "0"))
  (run(source, (result: 0.0) + known, 0, 1).final.result, none, tree)
}

#let position(x, what, where) = {
  if x in (none, auto, "") { return none }
  if type(x) == str { x = float(ascii(x).replace(",", ".")) }
  if type(x) not in (int, float) { fail(where, ": ", what, " is a number of columns or rows, such as 3 or 1.5") }
  if x == calc.round(x) { int(x) } else { float(x) }
}

#let name-pattern = regex("^[\p{L}_][\p{L}\p{N}_]*$")

// Keys of a model value that are not variables.
#let own-keys = ("numodel", "steps")

#let read-variables(items, model) = {
  let vars = (:)
  let known = (:) // the start values up to here
  for item in items {
    let name = item.name
    if type(name) != str or name.match(name-pattern) == none {
      fail(model, ": ", repr(name), " cannot be the name of a variable; use letters, digits and _, such as \"V\"")
    }
    let where = model + ", variable " + name
    if name in reserved or name in own-keys {
      fail(where, ": this name has a meaning of its own", if name in reserved { " in the rules" }, "; choose another one, such as \"", upper(name), "\"")
    }
    if item.type not in types { fail(where, ": unknown type ", repr(item.type), "; use \"stock\", \"aux\", \"constant\" or \"system\"") }
    let digits = item.digits
    if item.decimals != none {
      if type(item.decimals) != int or item.decimals < 0 { fail(where, ": decimals is a whole number") }
      digits = (decimals: item.decimals)
    } else if type(digits) != int or digits < 0 { fail(where, ": give the significant figures as a whole number") }
    let (value, typed, start-tree) = start-of(item, known, where)
    known.insert(name, if value == none { 0.0 } else { value })
    let symbol = symbol-content(item.symbol)
    vars.insert(name, item + (
      symbol: symbol,
      value: value,
      typed: typed,
      start-tree: start-tree,
      atoms: parse-unit(if blank-value(item.unit) { none } else { item.unit }),
      type: types.at(item.type),
      type-as-typed: item.type,
      significant: item.digits,
      digits: if type(digits) == int { calc.max(digits, 1) } else { digits },
      gridx: position(item.gridx, "gridx", where),
      gridy: position(item.gridy, "gridy", where),
      // The time step is no part of the graphic model, whatever its type.
      step: lower(name) in ("dt", "delta_t", "δt") or item.symbol == "dt",
    ))
  }
  vars
}

// Whether a tree uses one of these functions.
#let calls(tree, names) = {
  if tree.k == "call" and tree.s in names { return true }
  for part in ("a", "b", "c", "e") {
    if part in tree and calls(tree.at(part), names) { return true }
  }
  for arg in tree.at("args", default: ()) { if calls(arg, names) { return true } }
  false
}

#let bulleted(list) = list.map(x => "\n  - " + x).join()

// The lowest or the highest value; NaN when there is one.
#let extreme(pick, values) = {
  let sum = values.sum()
  if sum != sum and values.any(x => x != x) { float.nan } else { pick(..values) }
}

// The first step in which a variable has a value: one without a start
// value has not been computed yet in step 0.  With RK4 step 0 holds the
// values that belong to the start state.
#let first-step(data, v) = if v.value == none and data.system == none { 1 } else { 0 }

#let build(name, declarations, settings) = {
  let model = "model " + name
  let declarations = declarations.filter(d => d != none and d != []).flatten()
  for item in declarations {
    if type(item) != dictionary or "kind" not in item {
      fail(model, ": ", repr(item), " is no part of a model; use mvar, mrule, mruletext and mstop")
    }
  }
  // Variables first, since a rule may use one that is declared later.  A
  // name for the second time replaces the variable where it stands.
  let latest = (:)
  for item in declarations { if item.kind == "mvar" { latest.insert(repr(item.name), item) } }
  let vars = read-variables(latest.values(), model)
  let names = vars.keys()

  let instructions = declarations.filter(d => d.kind == "instruction")
  let program = ()
  for item in declarations {
    if item.kind not in ("mvar", "instruction") { program = place(program, item, model) }
  }
  program = program.map(row => {
    if row.kind == "text" { return row }
    let where = model + if row.kind == "rule" { ", rule for " + repr(row.target).trim("\"") } else { ", stop condition" }
    if row.kind == "rule" and row.target not in names { fail(where, ": there is no mvar for it") }
    let source = row.source
    if type(source) in (int, float) { source = ascii(source) }
    if type(source) == content and source.func() == raw { source = source.text }
    if type(source) != str { fail(where, ": write the expression as a string, \"V + G * Dt\"") }
    let tokens = tokenize(source, names, where)
    row + (tokens: tokens, tree: parse(tokens, source, where))
  })
  let rules = program.filter(row => row.kind == "rule")
  let trees = rules.map(row => (row.target, row.tree))
  let stop = program.find(row => row.kind == "stop")

  // The equations of RK4, or in plain words why there are none.
  let system = none
  if settings.method == "rk4" {
    let problems
    let notes
    (system, problems, notes) = analyse(vars.pairs().map(((name, v)) => ((name): v.type)).join(), trees)
    if trees.any(((_, tree)) => calls(tree, ("rand", "randint"))) {
      problems.push("a rule uses random numbers; a differential equation has none")
    }
    if problems != () {
      fail(
        model, " cannot be computed with method: \"rk4\":", bulleted(problems),
        "\n  RK4 solves differential equations. Every stock needs a rule of the form X + rate*dt, and no rule may use a value of the previous step. Change the rules named above, or leave out method",
      )
    }
    for note in notes { warn(model, ", method rk4: ", note) }
  }

  // Without a stop condition there is only a text model.
  let start = vars.pairs().map(((name, v)) => ((name): if v.value == none { 0.0 } else { v.value })).join()
  let source = if stop != none and vars != (:) {
    if system != none { rk4-source(names, system, stop.tree) } else { euler-source(names, trees, stop.tree) }
  }
  let data = (
    name: name, settings: settings, declarations: declarations,
    vars: vars, program: program, system: system, source: source, start: start,
    instruction: instructions.at(-1, default: none),
  )
  let result = if source != none { run(source, start, settings.maxiter, settings.seed) }
  if result != none and result.endless {
    warn(model, " stopped after ", str(settings.maxiter), " steps, the safety limit maxiter. Check the stop condition ", stop.source)
  }
  let values = (:)
  for (name, v) in vars {
    let series = if result != none { result.series.at(name) }
    if series != none and first-step(data, v) < series.len() { series = series.slice(first-step(data, v)) }
    values.insert(name, (
      value: if result != none { clean(result.final.at(name)) } else { start.at(name) },
      min: if series != none { clean(extreme(calc.min, series)) },
      max: if series != none { clean(extreme(calc.max, series)) },
    ))
  }
  (data: data, steps: if result != none { result.steps }, values: values)
}
