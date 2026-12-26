// A model as plain text, in the language of Coach or in English: to paste
// into modelling software, or to show as it would be typed there.
//
// Coach reads some expressions differently than the rules of a model:
//   - a sign and a power have the same priority, from left to right, so
//     -x^2 and a^b^c need parentheses of their own;
//   - comparisons next to EN and OF stand in parentheses;
//   - every product has its sign, 1/2pi is 1/(2*Pi).
// Parentheses that were typed stay; others come only where they must.

#import "../../numodel-plot/src/unit.typ": prefix-key, prefix-symbols
#import "../../numodel-plot/src/number.typ": ascii
#import "expr.typ": fail
#import "model.typ": warn
#import "value.typ": data-of
#import "words.typ": words-of

// ----- Names -----

// Words with a meaning of their own in Coach.
#let coach-words = (
  "aan abs afgeleide afgeleideglad als anders arccos arcsin arctan bezier bit cos dan delta deltafil doe domein drukaf "
    + "eenheidstap eindals einddoe eindfunctie eindprocedure en entier exp fac filter functie geluid herhaal histogram "
    + "index integraal kolom ln log looptijd max min niet niveau of pi procedure puls pulsherhaald rand repeteer "
    + "resettellers round sin slaop som spline sqr sqrt stop stopwatch tan teken tel teller totdat tothier tussentijd "
    + "tweedeafgeleide tweedeafgeleideglad uit wacht wasbithoog wasbitlaag wisdata wordt zetaan zetaanabsoluut "
    + "zetniveau zetuit zetuitabsoluut zodra zolang"
).split(" ")
#let same-letters = ("ϵ": "ε", "ϕ": "φ", "ϑ": "θ", "ϱ": "ρ", "\u{2212}": "-", "\u{b5}": "μ")
#let accent-names = ("\u{20d7}": "vec", "\u{302}": "hat", "\u{303}": "tilde", "\u{304}": "bar", "\u{307}": "dot", "\u{308}": "ddot")

// The characters of a symbol: F_"res" -> F_res.
#let letters(c) = {
  if c == none { return "" }
  if type(c) == str { return c }
  let kind = repr(c.func())
  let part(key) = letters(c.at(key, default: none))
  if kind in ("text", "symbol") { letters(c.text) } else if kind == "attach" {
    let (above, below) = (part("t") + part("tr"), part("b") + part("br"))
    part("base")
    if below != "" { "_" + below }
    if above.match(regex("^'+$")) != none { above } else if above != "" { "^" + above }
  } else if kind in ("space", "h") { " " } else if kind == "primes" { "'" * c.count } else if kind == "frac" { part("num") + "/" + part("denom") } else if (
    kind == "accent"
  ) { accent-names.at(c.accent, default: "") + part("base") } else if "children" in c.fields() {
    c.children.map(letters).join(default: "")
  } else { part("body") + part("child") + part("radicand") }
}

// Coach takes letters, Greek ones too, digits and _ as they are; any
// other name stands in brackets: [t_1/2], [Max].
#let bare-name = regex("^[A-Za-z_\u{391}-\u{3c9}\u{2206}\u{b5}][A-Za-z0-9_\u{391}-\u{3c9}\u{2206}\u{b5}]*$")
#let plain-name(symbol) = {
  let name = letters(symbol).clusters().map(c => same-letters.at(c, default: c)).join(default: "").replace(regex("\s"), "")
  if name.match(bare-name) != none and lower(name) not in coach-words { name } else { "[" + name + "]" }
}
#let plain-names(vars, model) = {
  let names = (:)
  for (key, v) in vars {
    let name = plain-name(v.symbol)
    if name in names.values() {
      warn("plaintext: two variables of model ", model, " are called ", name, "; one of them becomes ", key)
      name = key
    }
    names.insert(key, name)
  }
  names
}

// ----- Units -----

// m s^-2 -> m/s^2; mol L^-1 s^-1 -> mol/(L*s); s^-1 -> 1/s
#let plain-unit(atoms) = {
  let (above, below) = ("", ())
  for a in atoms {
    if "content" in a { a = (prefix: 0, symbol: letters(a.content).replace(regex("\s"), ""), power: 1) }
    let symbol = prefix-symbols.at(prefix-key(a.prefix)).replace("μ", "u") + ("Ω": "Ohm", "′": "'", "″": "''").at(a.symbol, default: a.symbol)
    let size = calc.abs(a.power)
    let factor = symbol + if size != 1 { "^" + ascii(size) }
    if a.power < 0 { below.push(factor) } else {
      above += if above != "" and not a.at("joined", default: false) { "*" } + factor
    }
  }
  if above == "" and below != () { "1" } else { above }
  if below.len() == 1 { "/" + below.first() } else if below != () { "/(" + below.join("*") + ")" }
}

// ----- Expressions -----

#let parens(s) = "(" + s + ")"
#let relations = ("<", ">", "<=", ">=", "=", "==", "!=")
// How tightly Coach binds: a higher level goes first.
#let level(tree) = {
  if tree.k == "bin" {
    if tree.op in relations { 30 } else { ("^": 60, "*": 50, "/": 50, "+": 40, "-": 40, "&&": 20, "||": 10).at(tree.op) }
  } else { (neg: 60, pos: 60, "not": 25, tern: 0).at(tree.k, default: 100) }
}

#let plain-number(s, w) = {
  let s = ascii(s).replace("e", "E")
  let s = if s.starts-with(".") { "0" + s } else { s }
  if w.decimal-separator == "comma" { s.replace(".", ",") } else { s }
}

// `w` are the words, `names` the plain names, `degrees` whether the
// program counts angles in degrees.
#let plain(tree, w, names, degrees) = {
  let of(t) = plain(t, w, names, degrees)
  // As a factor.
  let factor(t) = if level(t) >= 100 { of(t) } else { parens(of(t)) }
  if tree.k == "num" { plain-number(tree.s, w) } else if tree.k == "var" { names.at(tree.s) } else if tree.k == "const" {
    (pi: w.pi, deg: parens(w.pi + "/180"), "true": "1", "false": "0").at(tree.s, default: tree.s)
  } else if tree.k == "paren" { parens(of(tree.e)) } else if tree.k in ("neg", "pos") {
    if tree.k == "neg" { "-" } else { "+" }
    factor(tree.e)
  } else if tree.k == "not" {
    w.not
    if tree.e.k != "paren" and level(tree.e) >= 100 { " " }
    factor(tree.e)
  } else if tree.k == "tern" {
    warn("plaintext: a conditional inside an expression has no form in Coach; use a variable of its own for it")
    parens(of(tree.c) + " ? " + of(tree.a) + " : " + of(tree.b))
  } else if tree.k == "bin" {
    let (op, a, b) = tree
    let own = level(tree)
    let (wrap-a, wrap-b) = if op in ("&&", "||") {
      (a, b).map(t => level(t) < own or (t.k == "bin" and t.op in relations))
    } else if op == "^" {
      // A negative number may be the exponent: A^-B.
      (level(a) <= 60, level(b) < 60 or (b.k == "bin" and b.op == "^") or (b.k in ("neg", "pos") and level(b.e) < 100))
    } else if op in relations { (level(a) <= own, level(b) <= own) } else {
      (level(a) < own, level(b) < own or (level(b) == own and (op in ("-", "/") or tree.juxt)))
    }
    if wrap-a { parens(of(a)) } else { of(a) }
    if op == "&&" { " " + w.and + " " } else if op == "||" { " " + w.or + " " } else if op == "==" { " = " } else if op == "!=" {
      " <> "
    } else if op in ("*", "/", "^") { op } else { " " + op + " " }
    if wrap-b { parens(of(b)) } else { of(b) }
  } else {
    let name = tree.s
    let args = tree.args.map(of)
    let one = args.at(0, default: "")
    let first() = factor(tree.args.first())
    let call(word, ..args) = word + parens(args.pos().join(if w.decimal-separator == "comma" { ";" } else { "," }))
    // The angle that sin (radians) or sind (degrees) gets, as the program
    // wants it, and the answer of an arc function.
    let in-degrees = name.ends-with("d") and name != "round"
    let angle() = if in-degrees == degrees { one } else if degrees { "180/" + w.pi + "*" + first() } else { w.pi + "/180*" + first() }
    let arc(word, x) = if in-degrees == degrees { call(word, x) } else if degrees {
      parens(w.pi + "/180*" + call(word, x))
    } else { parens("180/" + w.pi + "*" + call(word, x)) }
    let stem = if in-degrees { name.slice(0, -1) } else { name }
    if name in ("sign", "abs", "sqrt", "exp", "ln", "min", "max", "fact") { call(w.at(name), ..args) } else if name == "floor" and (
      args.len() == 1
    ) { call(w.int, one) } else if name == "ceil" and args.len() == 1 { parens("-" + call(w.int, "-" + first())) } else if (
      name == "trunc" and args.len() == 1
    ) { call(w.sign, one) + "*" + call(w.int, call(w.abs, one)) } else if name in ("floor", "ceil", "trunc", "round") {
      // With decimals: Round(x*10^n)/10^n.
      if args.len() == 1 { return call(w.round, one) }
      let power = "10^" + factor(tree.args.at(1))
      let scaled = first() + "*" + power
      parens((
        round: call(w.round, scaled), floor: call(w.int, scaled), ceil: "-" + call(w.int, "-" + scaled),
        trunc: call(w.sign, one) + "*" + call(w.int, call(w.abs, scaled)),
      ).at(name) + "/" + power)
    } else if name == "logb" { call(w.int, call(w.log10, call(w.abs, one))) } else if stem in ("sin", "cos", "tan") {
      call(w.at(stem), angle())
    } else if stem in ("cot", "csc", "sec") {
      parens("1/" + call(w.at((cot: "tan", csc: "sin", sec: "cos").at(stem)), angle()))
    } else if stem in ("asin", "acos") { arc(w.at(stem), one) } else if stem == "atan" and args.len() == 2 {
      warn("plaintext: atan(y, x) becomes ", w.atan, "(y/x), which does not know the quadrant")
      arc(w.atan, first() + "/" + factor(tree.args.at(1)))
    } else if stem == "atan" { arc(w.atan, one) } else if stem in ("acot", "acsc", "asec") {
      arc(w.at((acot: "atan", acsc: "asin", asec: "acos").at(stem)), "1/" + first())
    } else if name == "rand" { w.rand } else {
      if name == "randint" and w.at("randint", default: name) == name { warn("plaintext: there is no word for randint()") }
      call(w.at(name, default: name), ..args)
    }
  }
}

// ----- The model -----

// A rule; a conditional becomes If, Then and Else on one row or, with
// `multiline`, on rows of their own.
#let plain-rule(left, tree, multiline, w, of) = {
  let tree = tree
  while tree.k == "paren" and tree.e.k == "tern" { tree = tree.e }
  if tree.k != "tern" { return (left + " := " + of(tree),) }
  let (yes, no) = (tree.a, tree.b).map(branch => plain-rule(left, branch, multiline, w, of))
  let when = w.if + " " + of(tree.c) + " " + w.then
  if multiline {
    (when, ..yes.map(row => "  " + row), w.else, ..no.map(row => "  " + row), w.endif)
  } else { ((when, ..yes, w.else, ..no, w.endif).join(" "),) }
}

/// The rules and the start values of a model as plain text, a string:
///   #raw(plaintext(ball), block: true)
#let plaintext(
  model,
  syntax: "NL", // "NL" is the language of Coach; or "EN", or a dictionary
  part: "all", // or "rules" or "start", without a heading
  blanks: "open", // gaps for the student; or "filled"
) = {
  let data = data-of(model, "plaintext")
  if part not in ("all", "rules", "start") { fail("plaintext: part is \"all\", \"rules\" or \"start\"") }
  if syntax == auto { syntax = "NL" }
  let w = words-of(syntax)
  let names = plain-names(data.vars, data.name)
  let of(tree) = plain(tree, w, names, data.settings.angles == "degrees")
  let open = blanks != "filled"
  let remark = "' "

  let rules = for row in data.program {
    if row.kind == "text" {
      // Of LaTeX the words, without the commands.
      let words = if "body-tex" in row {
        row.body-tex.replace(regex("\\\\[A-Za-z]+\\s*"), " ").replace(regex("[{}$\\\\]"), "")
      } else { letters(row.body) }
      (remark + words.replace(regex("\\s+"), " ").trim(),)
    } else if row.kind == "rule" {
      if row.blank and open { (remark + names.at(row.target) + " := ...",) } else {
        plain-rule(names.at(row.target), row.tree, row.multiline, w, of)
      }
    } else {
      let condition = if row.blank and open { "..." } else { of(row.tree) }
      ((if row.blank and open { remark }) + (w.if, condition, w.then, w.stop, w.endif).join(" "),)
    }
  }

  // The units as remarks, in a column.
  let values = data.vars.pairs().filter(((key, v)) => v.value != none).map(((key, v)) => {
    if v.blank and open { return (remark + names.at(key) + " := ...", "") }
    let value = if v.start-tree != none { of(v.start-tree) } else { plain-number(v.typed, w) }
    (names.at(key) + " := " + value, plain-unit(v.atoms))
  })
  let width = calc.max(0, ..values.filter(((left, unit)) => not left.starts-with(remark)).map(((left, unit)) => left.clusters().len()))
  let start = values.map(((left, unit)) => {
    if unit == "" { left } else { left + " " * (width - left.clusters().len() + 2) + "'" + unit }
  })

  let block(rows) = if rows == none { "" } else { rows.join("\n", default: "") + "\n" }
  if part == "rules" { block(rules) } else if part == "start" { block(start) } else {
    remark + w.rules + "\n" + block(rules) + "\n" + remark + w.start-values + "\n" + block(start)
  }
}
