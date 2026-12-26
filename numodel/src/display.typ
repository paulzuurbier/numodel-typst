// Rules as formulas: v = v + a . dt, IF t >= 5 THEN STOP ENDIF.

#import "../../numodel-plot/src/unit.typ": number-content, parse-number
#import "expr.typ": bare, strength

// ----- What the text model writes instead of a function of l3fp -----

// Trees with a few nodes more:
//   (k: "word", s: "sin", args: (...))   a function of the syntax
//   (k: "skew", a: ..., b: ...)          a small slashed fraction
#let num(s) = (k: "num", s: s)
#let word(s, ..args) = (k: "word", s: s, args: args.pos())
#let binary(op, a, b) = (k: "bin", op: op, a: a, b: b, juxt: false)
#let skew(a, b) = (k: "skew", a: a, b: b)
#let (half-circle, one, half-turn) = ((k: "const", s: "pi"), num("1"), num("180"))

// `degrees` tells whether SIN of the program that the text model is
// written for takes degrees.
#let rewrite-call(name, args, degrees) = {
  if name == "rand" { return (k: "word", s: "rand") }
  let x = args.first()
  if name in ("abs", "sign", "sqrt", "exp", "ln", "fact", "min", "max") { return word(name, ..args) }
  if name == "randint" { return word("randint", ..args) }
  if name == "logb" { return word("int", word("log10", word("abs", x))) }
  if name in ("round", "floor", "ceil", "trunc") {
    if args.len() == 2 {
      // round(x, 2) = ROUND(x . 10^2)/10^2
      let power = binary("^", num("10"), args.last())
      return binary("/", rewrite-call(name, (binary("*", x, power),), degrees), power)
    }
    if name == "round" { return word("round", x) }
    if name == "floor" { return word("int", x) }
    if name == "ceil" { return (k: "neg", e: word("int", (k: "neg", e: x)), computed: true) }
    return binary("*", word("sign", x), word("int", word("abs", x)))
  }

  // Angles.  sind(x) is SIN(pi/180 . x) for a program in radians, and
  // sin(x) is SIN(180/pi . x) for one in degrees; the inverse functions
  // the other way round.
  let in-degrees = name.ends-with("d")
  let radian = if in-degrees { name.slice(0, -1) } else { name }
  let same = in-degrees == degrees
  let to-radians = skew(half-circle, half-turn)
  let to-degrees = skew(half-turn, half-circle)
  // A factor in front of -a needs parentheses: SIN(pi/180 . (-a)).
  let signed(t) = t.k in ("neg", "pos") or (t.k == "bin" and signed(t.a))
  let factor(f, x) = if same { x } else { binary("*", f, if signed(x) { (k: "paren", e: x) } else { x }) }
  let reciprocal = (cot: "tan", csc: "sin", sec: "cos", acot: "atan", acsc: "asin", asec: "acos")
  let base = reciprocal.at(radian, default: radian)
  if radian.starts-with("a") {
    let value = if args.len() == 2 {
      // The angle of the point (x, y).
      word(base, ..if radian == "acot" { args.rev() } else { args })
    } else { word(base, if radian in reciprocal { skew(one, x) } else { x }) }
    factor(if in-degrees { to-degrees } else { to-radians }, value)
  } else {
    let value = word(base, factor(if in-degrees { to-radians } else { to-degrees }, x))
    if radian in reciprocal { skew(one, value) } else { value }
  }
}
#let rewrite(tree, degrees) = {
  if tree.k == "call" {
    let args = ()
    for arg in tree.args { args.push(rewrite(arg, degrees)) }
    return rewrite-call(tree.s, args, degrees)
  }
  for part in ("a", "b", "c", "e") {
    if part in tree { tree.at(part) = rewrite(tree.at(part), degrees) }
  }
  if tree.k == "const" and tree.s == "deg" { skew(half-circle, half-turn) } else { tree }
}

// ----- From a tree to maths -----

#let gap = h(0.33em)
// Typst may end a line after a relation, but not after one of this class.
#let unbroken(sign, space) = h(space) + math.class("normal", sign) + h(space)
// A little wider than an equals sign within a formula.
#let assign = h(4em / 9) + $=$.body + h(4em / 9)
#let signs = (
  "+": $+$.body, "-": $-$.body, "*": $dot.op$.body, "/": $\/$.body,
  "<": $<$.body, ">": $>$.body, "<=": $lt.eq.slant$.body, ">=": $gt.eq.slant$.body,
  "=": $=$.body, "==": $=$.body, "!=": $eq.not$.body,
)
#let bracketed(x) = $\(#x\)$.body

// A comparison of these, such as h < 600, stays on one line.
#let short(tree) = tree.k in ("var", "num", "const") or (tree.k == "neg" and short(tree.e))

// The strength of a rewritten tree, see expr.typ.
#let hold(tree) = {
  if tree.k in ("word", "skew") { 100 } else if "computed" in tree { 5 } else { strength(tree) }
}

// `symbols`: name -> content.  `cfg` has words and sep, the decimal mark, and
// perhaps `text`, the arguments of `text` for a word within the formula.
// A part that holds together less than `need` gets parentheses; the user
// has typed those it needs, but not around what comes from a rewrite.
#let formula(tree, symbols, cfg, need: 0) = {
  if hold(tree) < need { return bracketed(formula(tree, symbols, cfg)) }
  let k = tree.k
  let word(name) = text(..cfg.at("text", default: (:)), cfg.words.at(name))
  let part(t, need) = formula(t, symbols, cfg, need: need)
  if k == "var" { return symbols.at(tree.s) }
  if k == "num" {
    // As typed, but with the decimal mark of the syntax.
    return if tree.s.match(regex("^\d+$")) != none { tree.s } else {
      number-content(parse-number(tree.s) + (keep: true), cfg.sep)
    }
  }
  if k == "const" { return (pi: $pi$.body, inf: $infinity$.body, nan: "NaN", "true": "1", "false": "0").at(tree.s) }
  if k == "paren" { return bracketed(part(tree.e, 0)) }
  if k == "neg" { return signs.at("-") + part(tree.e, 6) }
  if k == "pos" { return signs.at("+") + part(tree.e, 6) }
  if k == "not" { return word("not") + gap + part(tree.e, 8) }
  if k == "skew" { return math.frac(part(tree.a, 0), part(tree.b, 100), style: "skewed") }
  if k == "word" and "args" not in tree { return word(tree.s) }
  if k == "word" {
    // With a decimal comma a semicolon keeps the arguments apart.
    let between = if cfg.sep == "," { $;$.body } else { $,$.body }
    let args = ()
    for arg in tree.args { args.push(part(arg, 0)) }
    return word(tree.s) + bracketed(args.join(between))
  }
  if k == "tern" {
    return {
      word("if") + gap + part(tree.c, 0) + gap + word("then") + gap + part(tree.a, 0)
      gap + word("else") + gap + part(tree.b, 0) + gap + word("endif")
    }
  }
  // Two operands.
  let op = tree.op
  let power = strength(tree)
  if op == "^" { return math.attach(part(tree.a, 10), t: part(bare(tree.b), 0)) }
  let a = part(tree.a, power)
  let b = part(tree.b, if op in ("-", "/") { power + 1 } else { power })
  if op == "+" and "computed" in tree.b { b = bracketed(b) }
  if tree.juxt { return a + b }
  if op in ("&&", "||") { return a + gap + word(if op == "&&" { "and" } else { "or" }) + gap + b }
  if op in ("<", ">", "<=", ">=", "=", "==", "!=") and short(tree.a) and short(tree.b) {
    return a + unbroken(signs.at(op), 5em / 18) + b
  }
  a + signs.at(op) + b
}

// ----- Lines of words and formulas -----

// IF h < 600 THEN is text with a formula in it.  So the words have the
// font of the text, as with \text in LaTeX, and in a narrow table the line
// can end at every word.
#let sentence(..parts) = parts.pos().filter(x => x != "").join([ ])

#let condition(tree, symbols, cfg, need: 0) = {
  let part(t, need) = condition(t, symbols, cfg, need: need)
  let loose = hold(tree) >= need
  if loose and tree.k == "not" { return sentence(cfg.words.at("not"), part(tree.e, 8)) }
  if loose and tree.k == "bin" and tree.op in ("&&", "||") {
    let power = strength(tree)
    return sentence(part(tree.a, power), cfg.words.at(if tree.op == "&&" { "and" } else { "or" }), part(tree.b, power))
  }
  math.equation(formula(tree, symbols, cfg, need: need))
}

// The rows of a rule: name = value, or a conditional on one row, or with
// `rows` on a row of its own for every part.  Each row is (level, body),
// where level counts the conditions around it.
#let assignment(left, tree, symbols, cfg, rows: false, level: 0) = {
  let words = cfg.words
  let inner = bare(tree)
  if inner.k != "tern" {
    let sign = if short(inner) { unbroken($=$.body, 4em / 9) } else { assign }
    return ((level, math.equation(left + sign + formula(tree, symbols, cfg))),)
  }
  let test = sentence(words.at("if"), condition(inner.c, symbols, cfg), words.then)
  let (yes, no) = {
    let next = level + if rows { 1 } else { 0 }
    let branch(t) = assignment(left, t, symbols, cfg, rows: rows, level: next)
    (branch(inner.a), branch(inner.b))
  }
  if rows {
    ((level, test),) + yes + ((level, words.at("else")),) + no + ((level, words.endif),)
  } else {
    ((level, sentence(test, yes.first().last(), words.at("else"), no.first().last(), words.endif)),)
  }
}

// A rule as it was typed, with the symbols of the variables.
#let verbatim(tokens, symbols) = {
  for (i, tk) in tokens.enumerate() {
    if tk.gap and i > 0 { raw(" ") }
    if tk.t == "var" { math.equation(symbols.at(tk.s)) } else { raw(tk.s) }
  }
}
