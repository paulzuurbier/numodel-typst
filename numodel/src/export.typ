// A model as the text of a LaTeX model file, the format of \exportmodel
// ("Model files" in the manual of the LaTeX package, format version 1).
//
// What came from a LaTeX file (readmodel) is written as it was there; for
// a model made in Typst, symbols and texts are translated.

#import "../../numodel-plot/src/number.typ": ascii
#import "../../numodel-plot/src/unit.typ": prefix-key, prefix-powers, prefix-symbols, unit-names, unit-symbols
#import "expr.typ": fail
#import "flow.typ": classify
#import "latex.typ": math-names
#import "layout.typ": arrange
#import "model.typ": symbol-content, warn
#import "value.typ": data-of

#let version = toml("../../typst.toml").package.version

// ----- LaTeX as TeX reads it back -----

// The space after a control word stays before an operator or a letter
// (\ballV + \ballA) and is left out before \, a parenthesis, ^, _ or a
// comma (\m\per\s).
#let tidy(tex) = tex.replace(regex("(\\\\[A-Za-z]+)\\s*([^\\\\\\s]?)"), m => {
  let (word, next) = m.captures
  word + if next != "" and next not in "{}[]()^_," { " " } + next
}).replace(regex("\\s+"), " ").trim()

#let spaced = ("+", "-", "=", "<", ">", "*") + ("cdot", "times", "leq", "geq", "leqslant", "geqslant", "neq", "approx").map(x => "\\" + x)
// Two pieces after each other; \Delta and t need a space between them.
#let glue(a, b) = {
  if a.match(regex("\\\\[A-Za-z]+$")) != none and b.starts-with(regex("[A-Za-z]")) { a + " " + b } else { a + b }
}
// The parts of a formula.  A space stays beside an operator only: Typst
// needs it in d t, which is dt in LaTeX.
#let formula(parts) = {
  let out = ""
  for (i, part) in parts.enumerate() {
    if part != " " { out = glue(out, part) } else if i > 0 and i + 1 < parts.len() {
      if parts.at(i - 1) in spaced or parts.at(i + 1) in spaced { out += " " }
    }
  }
  out
}
#let braced(tex) = if tex.clusters().len() == 1 { tex } else { "{" + tex + "}" }

#let text-characters = (
  "\\": "\\textbackslash{}", "~": "\\~{}", "^": "\\^{}",
  "\u{a0}": "~", "\u{2009}": "\\,", "\u{202f}": "\\,", "\u{2212}": "$-$",
)
#let escaped(text) = text.clusters().map(c => {
  if c in "{}#$%&_" { "\\" + c } else { text-characters.at(c, default: c) }
}).join(default: "")

// ----- Maths -----

// Character -> command; of two commands for one character the first.
#let commands = {
  for (name, character) in math-names.pairs().rev() { ((character): "\\" + name) }
  ("\u{2212}": "-", "\u{2217}": "*", "·": "\\cdot", "′": "'", "∶": ":")
}
#let accents = (
  "\u{20d7}": "vec", "→": "vec", "\u{302}": "hat", "^": "hat", "\u{303}": "tilde", "∼": "tilde", "\u{304}": "bar",
  "¯": "bar", "\u{307}": "dot", "\u{308}": "ddot",
)
#let operators = ("sin", "cos", "tan", "ln", "log", "exp", "min", "max", "lim", "arcsin", "arccos", "arctan")

#let math-tex(c) = {
  if c == none { return "" }
  let kind = if type(c) == str { "text" } else { repr(c.func()) }
  let text = if type(c) == str { c } else if kind in ("text", "symbol") { c.text }
  if type(text) == content { return math-tex(text) }
  if kind == "text" and text.match(regex("^[\d.]*$")) == none { "\\text{" + escaped(text) + "}" } else if text != none {
    text.clusters().map(ch => {
      commands.at(ch, default: if ch in "{}#$%&_" { "\\" + ch } else { ch })
    }).fold("", glue)
  } else if kind == "space" { " " } else if kind == "attach" {
    let part(key) = math-tex(c.at(key, default: none))
    let base = part("base")
    let (above, below) = (part("t") + part("tr"), part("b") + part("br"))
    let primes = if above.match(regex("^'+$")) != none { above }
    if part("tl") + part("bl") != "" { "{}" }
    if part("bl") != "" { "_" + braced(part("bl")) }
    if part("tl") != "" { "^" + braced(part("tl")) }
    base
    primes
    if below != "" { "_" + braced(below) }
    if primes == none and above != "" { "^" + braced(above) }
  } else if kind == "primes" { "'" * c.count } else if kind == "frac" {
    "\\frac{" + math-tex(c.num) + "}{" + math-tex(c.denom) + "}"
  } else if kind == "root" {
    let index = math-tex(c.at("index", default: none))
    "\\sqrt" + if index != "" { "[" + index + "]" } + "{" + math-tex(c.radicand) + "}"
  } else if kind == "accent" {
    "\\" + accents.at(c.accent, default: "hat") + "{" + math-tex(c.base) + "}"
  } else if kind in ("overline", "underline") { "\\" + kind + "{" + math-tex(c.body) + "}" } else if kind == "op" {
    let name = if type(c.text) == str { c.text } else { c.text.at("text", default: "") }
    if name in operators { "\\" + name } else { "\\operatorname{" + name + "}" }
  } else if kind == "h" {
    let em = if c.amount.em == 0 { c.amount.abs / 10pt } else { c.amount.em }
    if em > 1.5 { "\\qquad" } else if em > 0.5 { "\\quad" } else if em > 0.25 { "\\;" } else if em > 0.2 { "\\:" } else { "\\," }
  } else if "children" in c.fields() { formula(c.children.map(math-tex)) } else if kind == "class" and c.body in ([,], $,$.body, $comma$.body) {
    "{,}" // a decimal comma
  } else {
    // Bold, upright and the like are not to be seen in the content.
    math-tex(c.at("body", default: c.at("child", default: none)))
  }
}

// An alias or a row of text: a formula, or text with formulas in it.
#let mixed-tex(c) = {
  if c == none { return "" }
  if type(c) == str { return math-tex(symbol-content(c)) }
  let kind = repr(c.func())
  if kind == "equation" { math-tex(c) } else if kind == "text" { "\\text{" + escaped(c.text) + "}" } else if kind == "space" {
    "\\ "
  } else if "children" in c.fields() {
    c.children.map(mixed-tex).fold("", glue).replace("}\\ \\text{", " ")
  } else { mixed-tex(c.at("body", default: c.at("child", default: none))) }
}

// ----- Text -----

#let quotes = "\u{e000}"
#let unknown = "\u{e001}" // a value that only the layout knows
#let text-tex(c) = {
  if c == none { return "" }
  if type(c) == str { return escaped(c) }
  let kind = repr(c.func())
  let styles = (strong: "textbf", emph: "emph", sub: "textsubscript", super: "textsuperscript", underline: "underline")
  if kind in ("text", "symbol") { escaped(c.text) } else if kind == "context" { unknown } else if kind == "space" { " " } else if kind == "raw" {
    "\\texttt{" + escaped(c.text) + "}"
  } else if kind == "parbreak" { "\n\n" } else if kind == "linebreak" { "\\\\ " } else if kind == "smartquote" {
    if c.at("double", default: true) { quotes } else { "'" }
  } else if kind == "equation" { "$" + tidy(math-tex(c)) + "$" } else if kind in styles {
    "\\" + styles.at(kind) + "{" + text-tex(c.body) + "}"
  } else if kind == "item" { "\n\n-- " + text-tex(c.body) + "\n\n" } else if "children" in c.fields() {
    c.children.map(text-tex).join(default: "")
  } else { text-tex(c.at("body", default: c.at("child", default: none))) }
}
// Paragraphs with an empty line between them, each on one line.
#let paragraphs(tex) = {
  let pairs = tex.split(quotes)
  let tex = pairs.enumerate().map(((i, part)) => if i == 0 { part } else if calc.odd(i) { "``" + part } else { "''" + part }).join()
  tex.split(regex("\n[ \t]*\n\s*|\\\\par\b")).map(tidy).filter(p => p != "").join("\n\n", default: "")
}

// ----- Units -----

// The abbreviations of siunitx.
#let abbreviations = (
  "fg pg ng ug mg g kg pm nm um mm cm dm m km as fs ps ns us ms s fmol pmol nmol umol mmol mol kmol pA nA uA mA A kA "
    + "mHz Hz kHz MHz GHz THz mN N kN MN Pa kPa MPa GPa pV nV uV mV V kV nW uW mW W kW MW GW uJ mJ J kJ meV eV keV MeV GeV "
    + "TeV fF pF F nF uF mF fH pH nH uH mH H nC mC uC C K dB"
).split(" ")
#let long-names = {
  for (name, symbol) in unit-names.pairs().rev() { if name != "bar" { ((symbol): name) } }
  (m: "metre", L: "litre", "°C": "degreeCelsius")
}
#let prefix-names = for (name, power) in prefix-powers { if name != "deka" { ((prefix-key(power)): name) } }

#let letters-only(name) = name.replace(regex("[^A-Za-z]"), "")
// (the macros of a unit, the units that the document has to know).
#let unit-tex(atoms) = {
  let (out, own) = ("", (:))
  for a in atoms {
    let power = a.at("power", default: 1)
    if power < 0 { out += "\\per" }
    let symbol = if "content" in a { a.content.at("text", default: "") } else { a.symbol }
    let prefix = if "content" in a { 0 } else { a.prefix }
    let short = (prefix-symbols.at(prefix-key(prefix)) + symbol).replace("μ", "u")
    out += if short in abbreviations { "\\" + short } else {
      let name = long-names.at(symbol, default: none)
      if name == none {
        name = letters-only(symbol)
        if name == "" { name = "ownunit" }
        own.insert(name, symbol)
      }
      if prefix != 0 { "\\" + prefix-names.at(prefix-key(prefix)) }
      "\\" + name
    }
    let size = calc.abs(power)
    out += if size == 1 { "" } else if size == 2 { "\\squared" } else if size == 3 { "\\cubed" } else { "\\tothe{" + ascii(size) + "}" }
  }
  (out, own)
}

// ----- Names, numbers and expressions -----

// A control sequence has letters only: F_w -> Fw, V2 -> Vtwo, α -> alpha.
#let tex-name(name) = {
  let digits = ("zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine")
  let out = name.clusters().map(c => {
    if c.match(regex("^\d$")) != none { digits.at(int(c)) } else if c in commands { commands.at(c).trim("\\") } else { letters-only(c) }
  }).join(default: "")
  if out == "" { "x" } else { out }
}
#let tex-names(names) = {
  let result = (:)
  for name in names {
    let tex = tex-name(name)
    while tex in result.values() { tex += "x" }
    result.insert(name, tex)
  }
  result
}

// 5972000000000000000000000 -> 5.972e24
#let number-tex(x) = {
  let s = ascii(if type(x) == decimal { str(x) } else { x })
  let m = s.match(regex("^(-?)(\d*)\.?(\d*)$"))
  if m == none { return s }
  let (sign, whole, fraction) = m.captures
  let digits = (whole + fraction).trim("0", at: start)
  let exponent = whole.len() - 1 - ((whole + fraction).len() - digits.len())
  let digits = digits.trim("0", at: end)
  if digits == "" or (exponent > -5 and exponent < 7) { return s }
  sign + digits.first() + if digits.len() > 1 { "." + digits.slice(1) } + "e" + ascii(exponent)
}

#let same-signs = ("≤": "<=", "⩽": "<=", "≥": ">=", "⩾": ">=", "≠": "!=", "·": "*", "⋅": "*", "×": "*", "\u{2212}": "-", "**": "^")
// Names after a number are part of it (1.5e-3) or constants (2pi).
#let word = regex("(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?|[\p{L}_][\p{L}\p{N}_]*|\*\*|[≤⩽≥⩾≠·⋅×\u{2212}]")
#let expression-tex(source, names, prefix) = tidy(source.replace(word, m => {
  if m.text in names { "\\" + prefix + names.at(m.text) + " " } else { same-signs.at(m.text, default: m.text) }
}))

// ----- The file -----

#let keylist(keys) = {
  let list = for (key, value) in keys {
    if value in (none, auto, false, "") { continue }
    (if value == true and key == "blank" { key } else { key + "=" + value },)
  }
  if list != none { "[" + list.join(", ") + "]" }
}

/// A model as a LaTeX file, for \input in a document with the LaTeX
/// package numodel or for the web app Modelleren; readmodel reads it back.
/// The answer is a string.  The section "Saving files" of the manual
/// shows how it becomes a file.
#let exportmodel(
  model,
  name: auto, // the prefix in LaTeX: letters only; auto makes it from the name
  positions: "auto", // or "fixed": every place as the diagram has it now
  diagram-style: "tight", // the diagram meant by "fixed"
  gridmaxx: 0,
) = {
  let data = data-of(model, "exportmodel")
  if positions not in ("auto", "fixed") { fail("exportmodel: positions is \"auto\" or \"fixed\"") }
  let prefix = if name == auto { tex-name(data.name) } else { name }
  if prefix.match(regex("^[A-Za-z]+$")) == none { fail("exportmodel: a name in LaTeX has letters only, not ", repr(prefix)) }
  let names = tex-names(data.vars.keys())
  let (angles, maxiter, method) = data.settings

  let spots = if positions == "fixed" {
    let rules = data.program.filter(row => row.kind == "rule").map(row => (row.target, row.tokens))
    let nodes = data.vars.pairs().map(((name, v)) => ((name): (type: v.type, x: v.gridx, y: v.gridy))).join(default: (:))
    arrange(nodes, classify(data.vars, rules), style: diagram-style, columns: gridmaxx).spots
  } else { (:) }
  // In TeX form as it was read, or translated.
  let given(item, key, translate) = {
    let tex = item.at(key + "-tex", default: none)
    if tex != none { tidy(tex) } else if item.at(key, default: none) == none { none } else { tidy(translate(item.at(key))) }
  }
  let aliases(item, ..keys) = keys.pos().map(key => {
    let tex = given(item, key, mixed-tex)
    ((key): if tex not in (none, "") { "{" + tex + "}" })
  }).join()

  let (own, declarations) = ((:), ())
  for (key, v) in data.vars {
    let (unit, new) = if "unit-tex" in v { (tidy(v.unit-tex), v.own-units) } else { unit-tex(v.atoms) }
    for (name, symbol) in new { if name not in own { own.insert(name, symbol) } }
    let at = if v.type != "system" and key in spots { spots.at(key) } else if v.gridx != none { (v.gridx, v.gridy) } else { (none, none) }
    let coordinate(x) = if x != none { ascii(x) }
    let start = if v.typed != none { number-tex(v.typed) } else if v.start in (none, "", []) { "" } else {
      expression-tex(v.start, names, prefix)
    }
    let options = (
      gridx: coordinate(at.first()), gridy: coordinate(at.last()),
      ..aliases(v, "alias", "aliasleft", "aliasright"),
      flowarrow-cloud-tip: if v.cloud != auto { repr(v.cloud) },
      start-format: v.start-format,
      decimals: if v.decimals != none { str(v.decimals) },
      blank: v.blank,
    )
    let arguments = (names.at(key), given(v, "symbol", math-tex), start, unit, str(v.significant), v.type-as-typed)
    declarations.push("\\mvar" + keylist(options) + arguments.map(x => "{" + x + "}").join())
  }

  let rows = data.program.map(row => {
    let expression() = "{" + if type(row.source) in (int, float) { number-tex(row.source) } else {
      expression-tex(if type(row.source) == content { row.source.text } else { row.source }, names, prefix)
    } + "}"
    if row.kind == "rule" {
      let options = (blank: row.blank, ..aliases(row, "alias", "aliasleft", "aliasright"))
      "\\mrule" + if row.multiline { "*" } + keylist(options) + "{" + names.at(row.target) + "}" + expression()
    } else if row.kind == "text" { "\\mruletext{" + given(row, "body", mixed-tex) + "}" } else {
      "\\mstop" + if row.at("star", default: false) { "*" } + keylist((blank: row.blank, ..aliases(row, "alias"))) + expression()
    }
  })

  let instruction = if data.instruction == none { "" } else {
    paragraphs(data.instruction.at("tex", default: none) + if "tex" not in data.instruction { text-tex(data.instruction.body) })
  }
  if unknown in instruction {
    warn("exportmodel: the instruction of model ", data.name, " has values that the document computes; they are left out")
    instruction = instruction.replace(unknown, "")
  }
  (
    "% numodel-model 1 (numodel-typst v" + version + ")",
    "\\newmodelprefix[angles=" + angles + ", engine=lua, maxiter=" + str(maxiter) + if method == "rk4" { ", method=rk4" } + "]{" + prefix + "}",
    ..own.pairs().map(((name, symbol)) => "\\mprovideunit{\\" + name + "}{" + escaped(symbol) + "}"),
    ..declarations, ..rows,
    ..if instruction != "" { ("\\begin{modelinstruction}", instruction, "\\end{modelinstruction}") },
    "",
  ).join("\n")
}
