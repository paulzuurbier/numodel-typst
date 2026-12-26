// What a document does with a model: newmodel, copymodel and the values.
//
// A model is a dictionary with a key per variable, so ball.V.qty is the
// start value of V with its unit and ball.V.max the highest value it got.

#import "../../numodel-plot/src/unit.typ": unit-content
#import "engine.typ": run
#import "expr.typ": fail
#import "model.typ": build, first-step
#import "number.typ": as-typed, clean, prefixed, rounded, shown, shown-value
#import "setup.typ": current

// ----- Values as they are printed -----

// The start value of a variable: rounded, or as typed when start-format
// is "input".
#let start-content(v, cfg, units: true) = {
  let format = if v.start-format == auto { cfg.start-format } else { v.start-format }
  let atoms = if units { v.atoms } else { () }
  if format == "input" and v.typed != none {
    return shown(as-typed(v.typed), atoms, per-mode: cfg.per-mode, sep: cfg.sep)
  }
  shown-value(v.value, v.digits, atoms, per-mode: cfg.per-mode, sep: cfg.sep)
}
#let prefixed-content(x, digits, atoms, cfg) = {
  if x != x or calc.abs(x) == float.inf { return shown-value(x, digits, atoms, per-mode: cfg.per-mode, sep: cfg.sep) }
  let (number, atoms) = prefixed(x, atoms, digits)
  shown(number, atoms, per-mode: cfg.per-mode, sep: cfg.sep)
}

/// A computed value as a number (mnum), with its unit (mqty) or with an
/// engineering prefix (mpre), rounded like the variable it belongs to:
///   #mqty(ball.V, ball.V.max)
#let mnum(variable, value) = context { let cfg = current((:)); shown-value(value, variable.digits, (), sep: cfg.sep) }
#let mqty(variable, value) = context {
  let cfg = current((:))
  shown-value(value, variable.digits, variable.atoms, per-mode: cfg.per-mode, sep: cfg.sep)
}
#let mpre(variable, value) = context prefixed-content(value, variable.digits, variable.atoms, current((:)))

#let accessors(v, result) = (
  value: result.value, // at the end, or the start value when nothing is computed
  start: v.value,
  min: result.min,
  max: result.max,
  text: v.symbol,
  unit: context math.equation(unit-content(v.atoms, current((:)).per-mode)),
  unitraw: v.unit,
  // The start value.
  num: if v.value != none { context start-content(v, current((:)), units: false) },
  qty: if v.value != none { context start-content(v, current((:))) },
  pre: if v.value != none { context prefixed-content(v.value, v.digits, v.atoms, current((:))) },
  type: v.type,
  digits: v.digits,
  atoms: v.atoms,
)

// ----- Models -----

#let make(name, declarations, settings) = {
  let (data, steps, values) = build(name, declarations, settings)
  let model = (numodel: data, steps: steps)
  for (key, v) in data.vars { model.insert(key, accessors(v, values.at(key))) }
  model
}

#let methods = (euler: "euler", rk4: "rk4", rungekutta: "rk4")
#let checked(settings) = {
  let (angles, maxiter, method, seed) = settings
  if angles not in ("radians", "degrees") { fail("angles is \"radians\" or \"degrees\", not ", repr(angles)) }
  if type(maxiter) != int or maxiter < 1 { fail("maxiter is a whole number of steps, not ", repr(maxiter)) }
  if type(seed) != int { fail("seed is a whole number, not ", repr(seed)) }
  let key = if type(method) == str { lower(method).replace("-", "") }
  if key not in methods { fail("there is no method ", repr(method), "; use \"euler\" or \"rk4\"") }
  settings + (method: methods.at(key))
}

/// A model: a name, for messages and legends, and its declarations.
///   #let ball = newmodel("ball",
///     mvar("T", $t$, 0, "s", 2, "system"),
///     ...
///     mrule("V", "V + G * Dt"),
///     mstop("Y <= 0"),
///   )
/// With a stop condition it is computed as well.
#let newmodel(
  name,
  angles: "radians", // of the program that the text model is written for
  maxiter: 20000, // the computation never does more steps
  method: "euler", // or "rk4"
  seed: 1, // for rand() and randint()
  ..declarations,
) = {
  if type(name) != str { fail("give newmodel a name first: newmodel(\"ball\", ...)") }
  if declarations.named() != (:) {
    fail("newmodel(\"", name, "\") has no setting ", declarations.named().keys().first())
  }
  let settings = checked((angles: angles, maxiter: maxiter, method: method, seed: seed))
  make(name, declarations.pos(), settings)
}

#let data-of(model, command) = {
  if type(model) != dictionary or "numodel" not in model {
    let hint = if type(model) == str { ": write " + command + "(" + model + "), without quotes" }
    fail(command, " needs a model made with newmodel", hint)
  }
  model.numodel
}

/// A new model with the declarations of another.
///   #let half = copymodel(ball, "half", Dt: 0.05)
///   #let task = copymodel(ball, "task", blank: ("V", "Y"))
///   #let drag = copymodel(ball, "drag", mrule("Fw", ..., replace: true), ...)
/// Name: value gives a start value; blank gives gaps in the rules for
/// these variables; angles, maxiter, method and seed change that setting.
#let copymodel(source, name, ..changes) = {
  let data = data-of(source, "copymodel")
  if type(name) != str { fail("give copymodel a name for the copy: copymodel(", data.name, ", \"copy\", ...)") }
  let settings = data.settings
  let starts = (:)
  let blank = ()
  for (key, value) in changes.named() {
    if key in settings { settings.insert(key, value) } else if key == "blank" {
      blank = if type(value) == str { value.split(",").map(x => x.trim()) } else { value }
    } else if key in data.vars { starts.insert(key, value) } else {
      fail("copymodel: model ", data.name, " has no variable ", key)
    }
  }
  let declarations = data.declarations.filter(d => d.kind != "instruction").map(d => {
    if d.kind == "mvar" and d.name in starts { d + (start: starts.at(d.name)) } else { d }
  })
  // The rules that are there after the changes.
  let gaps = blank.map(target => (kind: "blank", target: target))
  make(name, declarations + changes.pos().flatten() + gaps, checked(settings))
}

/// The instruction that goes with a model, wherever and as often as it is
/// wanted.
#let modelinstructiontext(model) = {
  let item = data-of(model, "modelinstructiontext").instruction
  if item != none { item.body }
}

/// The names of the variables of a model, in the order of declaration.
#let mvars(model) = data-of(model, "mvars").vars.keys()

// ----- The steps -----

#let variable(model, name, command) = {
  let data = data-of(model, command)
  if name not in data.vars {
    fail(command, ": model ", data.name, " has no variable ", repr(name), "; it has ", data.vars.keys().join(", "))
  }
  data.vars.at(name)
}
// Every value of the computation, step by step.
#let steps-of(model, command) = {
  let data = data-of(model, command)
  if data.source == none {
    fail(command, ": model ", data.name, " is not computed, since it has no stop condition; add mstop(\"...\")")
  }
  run(data.source, data.start, data.settings.maxiter, data.settings.seed).series
}

/// The value of a variable at a step: step 0 has the start values, step
/// -1 is the last one.
///   #mqty(ball.V, mstep(ball, "V", 10))
#let mstep(model, name, step) = {
  let _ = variable(model, name, "mstep")
  let series = steps-of(model, "mstep").at(name)
  let n = series.len()
  if type(step) != int or step >= n or step < -n {
    fail("mstep: model ", model.numodel.name, " has no step ", repr(step), "; its steps are 0 to ", str(n - 1), ", or -1 for the last one and so on")
  }
  clean(series.at(step))
}

/// The value of a variable in the first step where another one reaches a
/// value, from the side where it starts:
///   #mqty(ball.V, mstepat(ball, "V", T: 2))
#let mstepat(model, name, ..at) = {
  let _ = variable(model, name, "mstepat")
  if at.pos() != () or at.named().len() != 1 { fail("mstepat: say when, as in mstepat(ball, \"V\", T: 2)") }
  let ((key, value),) = at.named().pairs()
  let _ = variable(model, key, "mstepat")
  let all = steps-of(model, "mstepat")
  let times = all.at(key)
  let value = float(value)
  // t = 0.99999999 counts as 1.
  let margin = 1e-9 * calc.max(1, calc.abs(value))
  let first = times.first()
  let reached = if first < value - margin { x => x >= value - margin } else if first > value + margin {
    x => x <= value + margin
  } else { x => true }
  let i = times.position(reached)
  if i == none {
    fail("mstepat: ", key, " never reaches ", str(value), " in model ", model.numodel.name, "; its last value is ", str(clean(times.last())))
  }
  clean(all.at(name).at(i))
}

// A sample is left out where it lies closer than L/most to the last one
// kept; both axes scaled to their range, L the length of the curve.  Flat
// stretches get fewer points, fast changes keep every step.
#let thinned(points, most) = {
  if most < 2 or points.len() <= most { return points }
  let scale(values) = {
    let span = calc.max(..values) - calc.min(..values)
    if span > 0 and span < float.inf { 1 / span } else { 0 }
  }
  let (sx, sy) = (scale(points.map(p => p.at(0))), scale(points.map(p => p.at(1))))
  let distance(p, q) = calc.norm((p.at(0) - q.at(0)) * sx, (p.at(1) - q.at(1)) * sy)
  let length = points.windows(2).map(((p, q)) => distance(p, q)).sum()
  let gap = length / most
  if gap == 0 { return points }
  let last = points.first()
  let kept = (last,)
  for p in points.slice(1, -1) {
    if distance(p, last) >= gap {
      kept.push(p)
      last = p
    }
  }
  kept + (points.last(),)
}

/// The computed points of two variables, for addplot of numodel-plot:
///   #drawplot(..., addplot(mcoords(ball, "T", "V")))
/// A variable without a start value has none in step 0, so that step is
/// left out.  With `points` a long series becomes shorter.
#let mcoords(model, x, y, points: 0) = {
  let from = calc.max(..(x, y).map(name => first-step(model.numodel, variable(model, name, "mcoords"))))
  let all = steps-of(model, "mcoords")
  let series = all.at(x).zip(all.at(y))
  if from < series.len() { series = series.slice(from) }
  thinned(series, points).map(p => p.map(clean))
}
