// The computation: rules become one Typst function that runs the model.
//
// As in LaTeX with engine=lua, the numbers are binary.  Ten steps of 0.1
// give 0.99999999999999989, so t >= 1 would hold one step late; every
// comparison therefore has a relative tolerance of 10^-9.
//
// Typst stops with an error at a division by zero, the root of a negative
// number and a comparison with NaN.  In a model they give inf or NaN, as
// in LaTeX: the helpers below see to that.

#import "expr.typ": bare, fail, functions, parse, tokenize, variables-of

#let (inf, nan) = (float.inf, float.nan)
#let is-nan(x) = x != x

// ----- Helpers for the generated code -----

#let truth(x) = if x { 1.0 } else { 0.0 }
#let tolerance(a, b) = 1e-9 * calc.max(1.0, calc.abs(a), calc.abs(b))
#let known(a, b) = a == a and b == b

#let helpers = {
  // 0 where one of the two is NaN; an infinite difference has no
  // tolerance.
  let compared(a, b, test) = if not known(a, b) { 0.0 } else if a == b {
    truth(test(0.0, 0.0))
  } else {
    let t = tolerance(a, b)
    if t == inf { truth(test(if a < b { -1.0 } else { 1.0 }, 0.0)) } else { truth(test(a - b, t)) }
  }
  // From 10^15 on a number is whole, and soon too large for calc.floor.
  let floor(x) = if calc.abs(x) < 1e15 { float(calc.floor(x)) } else { x }
  // x^n with the answers of C where Typst has none.
  let power(a, b) = {
    let size = calc.abs(a)
    if a == 1.0 or b == 0.0 { 1.0 } else if not known(a, b) { nan } else if calc.abs(b) < 1e-300 { 1.0 } else if a == 0.0 {
      if b < 0.0 { inf } else { 0.0 }
    } else if calc.abs(b) == inf {
      if size == 1.0 { 1.0 } else if (size > 1.0) == (b > 0.0) { inf } else { 0.0 }
    } else if a < 0.0 and b != floor(b) { nan } else { calc.pow(a, b) }
  }
  // With n decimals: f(x 10^n) / 10^n.
  let scaled(x, n, f) = {
    if is-nan(x) or calc.abs(x) == inf { return x }
    let s = calc.pow(10.0, n)
    f(x * s) / s
  }
  let finite(x, f) = if is-nan(x) or calc.abs(x) == inf { nan } else { f(x) }
  let within-one(x, f) = if is-nan(x) or calc.abs(x) > 1.0 { nan } else { f(x) / 1rad }
  let atan(x) = if is-nan(x) { nan } else { calc.atan(x) / 1rad }
  let atan2(y, x) = if not known(y, x) { nan } else { calc.atan2(x, y) / 1rad }
  (
    // Comparisons and logic: 1 or 0, but && and || give one of their
    // operands.
    lt: (a, b) => compared(a, b, (d, t) => d < -t),
    le: (a, b) => compared(a, b, (d, t) => d <= t),
    gt: (a, b) => compared(a, b, (d, t) => d > t),
    ge: (a, b) => compared(a, b, (d, t) => d >= -t),
    eq: (a, b) => compared(a, b, (d, t) => calc.abs(d) <= t),
    ne: (a, b) => compared(a, b, (d, t) => calc.abs(d) > t),
    both: (a, b) => if a == 0.0 { a } else { b },
    either: (a, b) => if a != 0.0 { a } else { b },
    negate: a => truth(a == 0.0),
    power: power,
    divided-by-zero: a => if is-nan(a) or a == 0.0 { nan } else if a > 0.0 { inf } else { -inf },
    // Functions.
    abs: x => calc.abs(x),
    sign: x => if is-nan(x) or x == 0.0 { 0.0 } else if x > 0.0 { 1.0 } else { -1.0 },
    sqrt: x => if is-nan(x) or x < 0.0 { nan } else { calc.sqrt(x) },
    exp: x => if is-nan(x) { nan } else if x > 709.78 { inf } else if x < -746.0 { 0.0 } else { calc.exp(x) },
    ln: x => if is-nan(x) or x < 0.0 { nan } else if x == 0.0 { -inf } else if x == inf { inf } else { calc.ln(x) },
    // Ties to even: round(2.5) = 2.
    round: (x, n: 0.0) => scaled(x, n, y => {
      let (f, d) = (floor(y), y - floor(y))
      if d > 0.5 or (d == 0.5 and calc.rem(f, 2.0) != 0.0) { f + 1.0 } else { f }
    }),
    trunc: (x, n: 0.0) => scaled(x, n, y => if y < 0.0 { -floor(-y) } else { floor(y) }),
    floor: (x, n: 0.0) => scaled(x, n, floor),
    ceil: (x, n: 0.0) => scaled(x, n, y => -floor(-y)),
    fact: x => {
      if is-nan(x) or x < 0.0 or x != floor(x) { return nan }
      if x > 170.0 { return inf }
      range(2, int(x) + 1).fold(1.0, (product, i) => product * i)
    },
    // The decimal exponent: logb(1234) = 3.
    logb: x => {
      if x == 0.0 { return -inf }
      if is-nan(x) or calc.abs(x) == inf { return calc.abs(x) }
      let x = calc.abs(x)
      let e = calc.floor(calc.log(x, base: 10))
      let power(e) = float("1e" + str(e).replace("\u{2212}", "-"))
      float(if power(e + 1) <= x { e + 1 } else if power(e) > x { e - 1 } else { e })
    },
    smallest: (..x) => if x.pos().any(is-nan) { nan } else { calc.min(..x) },
    largest: (..x) => if x.pos().any(is-nan) { nan } else { calc.max(..x) },
    sin: x => finite(x, calc.sin),
    cos: x => finite(x, calc.cos),
    tan: x => finite(x, calc.tan),
    asin: x => within-one(x, calc.asin),
    acos: x => within-one(x, calc.acos),
    atan: atan,
    atan2: atan2,
  )
}

// ----- From a tree to Typst code -----

#let literal(s) = repr(float(s))
#let quotient(a, b) = "{ let (n, d) = (" + a + ", " + b + "); if d == 0.0 { divided-by-zero(n) } else { n / d } }"
#let operator-names = (
  "<": "lt", "<=": "le", ">": "gt", ">=": "ge", "=": "eq", "==": "eq", "!=": "ne",
  "&&": "both", "||": "either", "^": "power",
)
#let degree = repr(calc.pi / 180)

// `cell` gives the code for a variable.
#let code(tree, cell) = {
  let k = tree.k
  if k == "num" { return literal(tree.s) }
  if k == "var" { return cell.at(tree.s) }
  if k == "const" {
    return (
      pi: "calc.pi", deg: degree, inf: "float.inf", nan: "float.nan",
      "true": "1.0", "false": "0.0",
    ).at(tree.s)
  }
  if k == "paren" or k == "pos" { return code(tree.e, cell) }
  if k == "neg" { return "(-" + code(tree.e, cell) + ")" }
  if k == "not" { return "negate(" + code(tree.e, cell) + ")" }
  if k == "tern" {
    return "(if " + code(tree.c, cell) + " != 0.0 { " + code(tree.a, cell) + " } else { " + code(tree.b, cell) + " })"
  }
  if k == "bin" {
    let (a, b) = (code(tree.a, cell), code(tree.b, cell))
    if tree.op in ("+", "-", "*") { return "(" + a + " " + tree.op + " " + b + ")" }
    if tree.op == "/" {
      let sure = tree.b.k == "num" and float(tree.b.s) != 0.0
      return if sure { "(" + a + " / " + b + ")" } else { quotient(a, b) }
    }
    return operator-names.at(tree.op) + "(" + a + ", " + b + ")"
  }
  // A function.
  let args = ()
  for arg in tree.args { args.push(code(arg, cell)) }
  let name = tree.s
  let call(f, ..x) = f + "(" + x.pos().join(", ") + ")"
  if name == "min" { return call("smallest", ..args) }
  if name == "max" { return call("largest", ..args) }
  if name in ("rand", "randint") {
    // Park and Miller's generator: the same numbers in every compilation.
    let draw = "{ seed = calc.rem(seed * 16807, 2147483647); (seed - 1) / 2147483646.0 }"
    if name == "rand" { return draw }
    let (low, high) = if args.len() == 1 { ("1.0", args.first()) } else { args }
    return "{ let (low, high) = (" + low + ", " + high + "); low + floor(" + draw + " * (high - low + 1.0)) }"
  }
  if name in ("round", "trunc", "ceil", "floor") and args.len() == 2 {
    return call(name, args.first(), "n: " + args.last())
  }
  // Angles: a name on d works in degrees; cot, csc, sec are 1/tan,
  // 1/sin and 1/cos, and acot(x) is atan(1/x).
  let degrees = name.ends-with("d") and name not in ("round", "rand")
  let radian = if degrees { name.slice(0, -1) } else { name }
  let reciprocal = (cot: "tan", csc: "sin", sec: "cos", acot: "atan", acsc: "asin", asec: "acos")
  let inverse = radian.starts-with("a") and radian.len() == 4
  if radian in ("sin", "cos", "tan", "asin", "acos", "atan") or radian in reciprocal {
    let base = reciprocal.at(radian, default: radian)
    let value = if inverse {
      if args.len() == 2 {
        call("atan2", ..if radian == "acot" { args.rev() } else { args })
      } else {
        call(base, if radian in reciprocal { quotient("1.0", args.first()) } else { args.first() })
      }
    } else {
      let angle = if degrees { "(" + degree + " * " + args.first() + ")" } else { args.first() }
      let value = call(base, angle)
      if radian in reciprocal { quotient("1.0", value) } else { value }
    }
    return if inverse and degrees { "(" + value + " / " + degree + ")" } else { value }
  }
  call(name, ..args)
}

// ----- The two methods -----

// The cells of the variables: "v0", "v1", ...
#let cells(names) = {
  for (i, name) in names.enumerate() { ((name): "v" + str(i)) }
}
// "v0, v1, v2," as a pattern or an array.
#let listed(items) = "(" + items.map(x => x + ", ").join() + ")"

// The function around the steps: it records every variable, counts, and
// stops when the condition holds, or after maxiter steps.
#let run-source(cell, stop, prepare, step) = {
  let v = cell.values()
  let r = range(v.len()).map(i => "r" + str(i))
  "(start, maxiter, seed) => {\n"
  "  let " + listed(v) + " = start\n"
  "  let " + listed(r) + " = " + listed(r.map(_ => "()")) + "\n"
  "  let (steps, endless) = (0, true)\n"
  prepare
  "  for _ in range(maxiter + 1) {\n"
  for (v, r) in v.zip(r) { "    " + r + ".push(" + v + ")\n" }
  "    steps += 1\n"
  "    if " + stop + " == 1.0 { endless = false; break }\n"
  step
  "  }\n"
  "  (steps, endless, " + listed(v) + ", " + listed(r) + ")\n"
  "}"
}

// Euler, step by step: the rules in their order, each with the newest
// values.
#let euler-source(names, rules, stop) = {
  let cell = cells(names)
  run-source(cell, code(stop, cell), "", {
    for (target, tree) in rules { "    " + cell.at(target) + " = " + code(tree, cell) + "\n" }
  })
}

// Runge-Kutta of the fourth order.  All stocks change at the same time;
// a recorded step holds the auxiliaries that belong to its stocks.
//   k1 = f(t, y)                 k2 = f(t + h/2, y + h/2 k1)
//   k3 = f(t + h/2, y + h/2 k2)  k4 = f(t + h, y + h k3)
//   y := y + h (k1 + 2 k2 + 2 k3 + k4) / 6
#let rk4-source(names, system, stop) = {
  let cell = cells(names)
  let (time, dt) = (cell.at(system.time), cell.at(system.dt))
  let n = range(system.stocks.len())
  let stock = system.stocks.map(((name, _)) => cell.at(name))
  let auxiliaries = {
    for (name, tree) in system.aux { "    " + cell.at(name) + " = " + code(tree, cell) + "\n" }
  }
  let rates(k) = {
    for (i, (_, tree)) in system.stocks.enumerate() {
      "    let " + k + str(i) + " = " + code(tree, cell) + "\n"
    }
  }
  // The state y + f k at time t.
  let state(t, f, k) = {
    "    " + time + " = " + t + "\n"
    for i in n { "    " + stock.at(i) + " = y" + str(i) + " + " + f + " * " + k(str(i)) + "\n" }
    auxiliaries
  }
  run-source(cell, code(stop, cell), auxiliaries, {
    "    let (t, h) = (" + time + ", " + dt + ")\n"
    for i in n { "    let y" + str(i) + " = " + stock.at(i) + "\n" }
    rates("a")
    state("t + h / 2.0", "h / 2.0", i => "a" + i)
    rates("b")
    state("t + h / 2.0", "h / 2.0", i => "b" + i)
    rates("c")
    state("t + h", "h", i => "c" + i)
    rates("d")
    state("t + h", "h", i => "((a" + i + " + 2.0 * b" + i + " + 2.0 * c" + i + " + d" + i + ") / 6.0)")
  })
}

// Run a model from its start values: (steps, endless, final, series), the
// last two per variable.
#let run(source, start, maxiter, seed) = {
  let f = eval(source, mode: "code", scope: helpers)
  let names = start.keys()
  // One seed gives one series; 1 to 2^31 - 2, well apart for 1, 2, 3.
  let seed = calc.rem(calc.rem(calc.abs(seed), 2147483646) * 48271 + 11, 2147483646) + 1
  let (steps, endless, last, series) = f(start.values(), maxiter, seed)
  (
    steps: steps,
    endless: endless,
    final: for (name, x) in names.zip(last) { ((name): x) },
    series: for (name, x) in names.zip(series) { ((name): x) },
  )
}
