// Models in LaTeX: read a file with the commands of the LaTeX package
// (\exportmodel, the web app Modelleren, or a document of your own).

#import "../../numodel-plot/src/unit.typ": parse-number, parse-unit, prefix-powers, quantity-content, single-unit, unit-content
#import "expr.typ": fail
#import "model.typ": warn
#import "setup.typ": current
#import "value.typ": newmodel

// ----- Tokens -----

// A command, an escaped character, a special character, or other text.
#let token = regex("\\\\[A-Za-z]+|\\\\[\\s\\S]|[{}\\[\\]*^_$~&]|[^\\\\{}\\[\\]*^_$~&]+")
#let tokens-of(tex) = tex.matches(token).map(m => m.text)
// Without comments: from a % to the end of the line, but not from \%.
#let without-comments(tex) = tex.replace("\r\n", "\n").split("\n").map(line => {
  let m = line.match(regex("^((?:[^\\\\%]|\\\\.)*)%"))
  if m == none { line } else { m.captures.first() }
}).join("\n", default: "")
#let is-command(t) = t.len() > 1 and t.starts-with("\\")
#let blank(t) = t.trim() == ""

// The token after white space.
#let skip(tokens, i) = {
  while i < tokens.len() and blank(tokens.at(i)) { i += 1 }
  i
}
// The group that starts at token i: (its tokens, the place after it).
#let group(tokens, i, open: "{", close: "}") = {
  let depth = 0
  for j in range(i, tokens.len()) {
    let t = tokens.at(j)
    if t in ("{", open) { depth += 1 } else if t in ("}", close) {
      depth -= 1
      if depth == 0 { return (tokens.slice(i + 1, j), j + 1) }
    }
  }
  fail("readmodel: a \"", close, "\" is missing after ", tokens.slice(i, calc.min(i + 8, tokens.len())).join())
}
// The argument of a command: a group, or one character or command.
#let argument(tokens, i) = {
  let i = skip(tokens, i)
  if i >= tokens.len() { return ((), i) }
  if tokens.at(i) == "{" { group(tokens, i) } else { ((tokens.at(i),), i + 1) }
}

// An optional argument [...] is skipped.
#let skip-options(tokens, i) = {
  let at = skip(tokens, i)
  if tokens.at(at, default: "") == "[" { group(tokens, at, open: "[", close: "]").last() } else { i }
}

// \\begin{...} before token i: (name, its tokens, the token after \\end{...}).
#let environment(tokens, i) = {
  let (name, start) = argument(tokens, i)
  let name = name.join(default: "")
  let depth = 1
  for j in range(start, tokens.len()) {
    if tokens.at(j) == "\\begin" { depth += 1 } else if tokens.at(j) == "\\end" { depth -= 1 }
    if depth == 0 { return (name, tokens.slice(start, j), argument(tokens, j + 1).last()) }
  }
  fail("readmodel: \\end{", name, "} is missing")
}

// ----- Characters -----

#let text-names = (
  "~": "\u{a0}", "\\ ": " ", "\\\n": " ", "\\,": "\u{2009}", "\\-": "\u{ad}", "\\/": "", "\\@": "", "\\quad": "\u{2003}", "\\qquad": "\u{2003}\u{2003}",
  "\\space": " ", "\\textbackslash": "\\", "\\textasciicircum": "^", "\\textasciitilde": "~", "\\textbullet": "•",
  "\\textendash": "–", "\\textemdash": "—", "\\textellipsis": "…", "\\euro": "€", "\\percent": "%", "\\celsius": "°C", "\\degreeCelsius": "°C",
  "\\ss": "ß", "\\o": "ø", "\\O": "Ø", "\\ae": "æ", "\\AE": "Æ", "\\oe": "œ", "\\OE": "Œ", "\\aa": "å", "\\AA": "Å", "\\l": "ł", "\\L": "Ł",
  "\\i": "ı", "\\j": "ȷ",
)
// An accent as the character that goes on top of the one before it.
#let accents = (
  "\\\"": "\u{308}", "\\'": "\u{301}", "\\`": "\u{300}", "\\^": "\u{302}", "\\~": "\u{303}", "\\=": "\u{304}", "\\.": "\u{307}",
  "\\c": "\u{327}", "\\v": "\u{30c}", "\\u": "\u{306}", "\\H": "\u{30b}", "\\r": "\u{30a}", "\\k": "\u{328}",
)
// Commands for one character in maths; most are of use in text as well.
#let math-names = (
  alpha: "α", beta: "β", gamma: "γ", delta: "δ", epsilon: "ϵ", varepsilon: "ε", zeta: "ζ", eta: "η", theta: "θ",
  vartheta: "ϑ", iota: "ι", kappa: "κ", lambda: "λ", mu: "μ", nu: "ν", xi: "ξ", pi: "π", varpi: "ϖ", rho: "ρ",
  varrho: "ϱ", sigma: "σ", varsigma: "ς", tau: "τ", upsilon: "υ", phi: "ϕ", varphi: "φ", chi: "χ", psi: "ψ",
  omega: "ω", Gamma: "Γ", Delta: "Δ", Theta: "Θ", Lambda: "Λ", Xi: "Ξ", Pi: "Π", Sigma: "Σ", Upsilon: "Υ",
  Phi: "Φ", Psi: "Ψ", Omega: "Ω",
  cdot: "⋅", cdots: "⋯", ldots: "…", dots: "…", times: "×", pm: "±", leq: "≤", le: "≤", leqslant: "⩽",
  geq: "≥", ge: "≥", geqslant: "⩾", neq: "≠", ne: "≠", approx: "≈", sim: "∼", propto: "∝", infty: "∞", circ: "∘",
  degree: "°", prime: "′", to: "→", rightarrow: "→", ell: "ℓ", hbar: "ℏ", partial: "∂", sum: "∑", "int": "∫",
  Box: "□", square: "□",
)

// Commands of siunitx, with the number of their arguments.
#let quantity-commands = ("\\qty": 2, "\\SI": 2, "\\num": 1, "\\unit": 1, "\\si": 1)
#let math-environments = ("equation", "equation*", "displaymath")

// The end of maths or a quantity that starts with token i - 1; i itself
// for anything else.  A dollar more than there should be is text.
#let end-of-piece(tokens, i) = {
  let t = tokens.at(i - 1)
  if t in quantity-commands {
    i = skip-options(tokens, i)
    for _ in range(quantity-commands.at(t)) { i = argument(tokens, i).last() }
  } else if t in ("$", "\\(", "\\[") {
    let twice = t == "$" and tokens.at(i, default: "") == "$"
    let end = range(i + int(twice), tokens.len()).find(j => tokens.at(j) == ("$": "$", "\\(": "\\)", "\\[": "\\]").at(t))
    if end != none { i = end + 1 + int(twice) }
  } else if t == "\\begin" and argument(tokens, i).first().join(default: "") in math-environments {
    i = environment(tokens, i).last()
  }
  i
}

// Text as TeX reads it: accents and letters put together, and no space
// after a command made of letters.  Maths and quantities stay as they are.
#let text-tokens(tokens) = {
  let out = ()
  let i = 0
  let after-word = false
  while i < tokens.len() {
    let t = tokens.at(i)
    i += 1
    if after-word and t.match(regex("^\\s")) != none {
      let space = t.match(regex("^\\s+")).text
      // An empty line still starts a paragraph.
      t = (if space.matches("\n").len() > 1 { "\n\n" }) + t.slice(space.len())
      if t == "" { continue }
    }
    after-word = false
    let end = end-of-piece(tokens, i)
    if end > i {
      out += tokens.slice(i - 1, end)
      i = end
      continue
    }
    if t in accents {
      i = skip(tokens, i)
      let next = tokens.at(i, default: "")
      let (base, rest) = ("", "")
      if next == "{" {
        let inner
        (inner, i) = group(tokens, i)
        base = inner.map(t => text-names.at(t, default: t)).join(default: "")
      } else {
        i += 1
        if is-command(next) {
          base = text-names.at(next, default: "")
          after-word = true // \"\i ef
        } else if next != "" {
          next = next.trim(at: start)
          base = next.clusters().first()
          rest = next.slice(base.len())
        }
      }
      let letter = base.clusters().at(0, default: "")
      let bare = ("ı": "i", "ȷ": "j").at(letter, default: letter)
      out.push((bare + accents.at(t)).normalize(form: "nfc") + base.slice(letter.len()) + rest)
      continue
    }
    after-word = t.match(regex("^\\\\[A-Za-z]")) != none
    if t in text-names { t = text-names.at(t) } else if after-word and t.slice(1) in math-names { t = math-names.at(t.slice(1)) }
    out.push(t)
  }
  out
}
// Without markup, for \\texttt and for text in maths.
#let plain(tokens) = text-tokens(tokens).map(t => {
  if t in ("{", "}") { "" } else if not is-command(t) { t } else if t.match(regex("^\\\\[A-Za-z]")) == none { t.slice(1) }
}).join(default: "")

// ----- Units and quantities -----

#let unit-words = ("per", "square", "cubic", "raiseto", "squared", "cubed", "tothe") + prefix-powers.keys()

// Units of the document's own become their symbol; one that is declared
// nowhere, its name.
#let unit-of(tex, units) = {
  let tex = tex.trim()
  if tex == "" { return none }
  let own = units.at(tex.trim("\\"), default: none)
  if own != none and tex.starts-with("\\") and own.contains(regex("[^\p{L}]")) { return [#own] }
  tex.replace("\\%", " percent ").replace(regex("\\\\([A-Za-z]+)"), m => {
    let name = m.captures.first()
    " " + units.at(name, default: name) + " "
  }).trim()
}

// What such a command before token i prints: (content, the token after it).
// `quantity-as`, a function of the number as typed (or none) and the atoms,
// gives something else than the maths of the document.
#let quantity(command, tokens, i, units, quantity-as: none) = {
  let i = skip-options(tokens, i)
  let (number, unit) = ((), ())
  if command in ("\\qty", "\\SI", "\\num") { (number, i) = argument(tokens, i) }
  if command != "\\num" { (unit, i) = argument(tokens, i) }
  let atoms = parse-unit(unit-of(unit.join(default: ""), units))
  let typed = plain(number).trim()
  if quantity-as != none { return (quantity-as(if number != () { typed }, atoms), i) }
  let number = if number != () { parse-number(typed) }
  let body = context {
    let cfg = current((:))
    math.equation(if command in ("\\unit", "\\si") { unit-content(atoms, cfg.per-mode) } else if number == none {
      // Not a number, such as \\qty{\\ldots}{m}.
      [#typed] + if atoms != () { $thin$.body + unit-content(atoms, cfg.per-mode) }
    } else {
      quantity-content(number + (keep: true), atoms, per-mode: cfg.per-mode, sep: cfg.sep)
    })
  }
  (body, i)
}

// ----- Maths -----

#let math-functions = (
  mathbf: "bold", boldsymbol: "bold", mathit: "italic", mathcal: "cal", mathbb: "bb", vec: "arrow", hat: "hat",
  bar: "macron", overline: "overline", underline: "underline", tilde: "tilde", dot: "dot", ddot: "dot.double",
  sqrt: "sqrt",
)
#let operators = (
  "sin", "cos", "tan", "cot", "sec", "csc", "arcsin", "arccos", "arctan", "sinh", "cosh", "tanh", "ln", "log", "lg", "exp",
  "max", "min", "lim", "sup", "inf", "det", "gcd", "deg", "dim", "ker", "arg",
)
#let math-ignored = (
  "left", "right", "big", "Big", "bigg", "Bigg", "displaystyle", "textstyle", "mathstrut", "limits", "nonumber", "relax",
)
#let math-text = ("text", "textrm", "textnormal", "textup", "mathrm", "mbox", "operatorname")
#let fractions = ("frac", "dfrac", "tfrac", "sfrac", "nicefrac")
#let math-spaces = (
  "\\,": "thin", "\\:": "med", "\\;": "thick", "\\ ": "space", "\\!": "", "~": "space",
  "\\quad": "quad", "\\qquad": "quad quad",
)

// Every character is a token of its own, as TeX reads them.
#let characters(tokens) = tokens.map(t => if is-command(t) { (t,) } else { t.clusters() }).flatten()

// What a script or a command takes: a group, or one character, or a
// command with its own arguments: F_\\text{w}.
#let script(tokens, i) = {
  let i = skip(tokens, i)
  let name = tokens.at(i, default: "").slice(calc.min(1, tokens.at(i, default: "").len()))
  if not is-command(tokens.at(i, default: "")) or name not in math-text + math-functions.keys() + fractions {
    return argument(tokens, i)
  }
  let end = argument(tokens, i + 1).last()
  if name in fractions { end = argument(tokens, end).last() }
  (tokens.slice(i, end), end)
}

// A quantity in maths has been set already; its token holds the name that
// Typst knows it by.
#let ready = "\\ready:"

// LaTeX maths as Typst maths: F_{\text{res}} becomes F_("res").
#let math-source(tokens) = {
  let tokens = characters(tokens)
  let source(tokens) = math-source(tokens).trim()
  // Text in maths, which may hold maths itself: \\text{if $x > 0$}.
  let text-source(tokens) = {
    let pieces = ()
    let run = ()
    let i = 0
    while i < tokens.len() {
      let t = tokens.at(i)
      i += 1
      if t != "$" and not t.starts-with(ready) {
        run.push(t)
        continue
      }
      if run != () { pieces.push(repr(plain(run))) }
      run = ()
      if t != "$" { pieces.push(t.slice(ready.len())) } else {
        let end = range(i, tokens.len()).find(j => tokens.at(j) == "$")
        if end == none { end = tokens.len() }
        pieces.push(source(tokens.slice(i, end)))
        i = end + 1
      }
    }
    if run != () or pieces == () { pieces.push(repr(plain(run))) }
    // Typst shows a space next to a string, TeX ignores it.
    pieces.fold("", (all, piece) => all + (if all != "" and not all.ends-with("\"") and not piece.starts-with("\"") { " " }) + piece)
  }
  let out = ""
  let i = 0
  while i < tokens.len() {
    let t = tokens.at(i)
    let name = if is-command(t) { t.slice(1) } else { "" }
    i += 1
    if blank(t) { continue }
    if t == "{" {
      let inner
      (inner, i) = group(tokens, i - 1)
      // The decimal comma of 9{,}81 has no space after it.
      out += if inner == (",",) { "class(\"normal\", comma)" } else { source(inner) }
    } else if t in ("_", "^") {
      let inner
      (inner, i) = script(tokens, i)
      out = out.trim(at: end) + t + "(" + source(inner) + ")"
    } else if t == "'" {
      out = out.trim(at: end) + "'"
    } else if t in math-spaces {
      out += math-spaces.at(t)
    } else if name in math-text {
      let inner
      (inner, i) = argument(tokens, i)
      let text = text-source(inner)
      out = out.trim(at: end) + (if not text.starts-with("\"") { " " }) + text
      if text.ends-with("\"") { continue }
    } else if name in math-functions {
      let inner
      (inner, i) = script(tokens, i)
      out += math-functions.at(name) + "(" + source(inner) + ")"
    } else if name in fractions {
      let (above, next) = script(tokens, i)
      let (below, next) = script(tokens, next)
      i = next
      out += "frac(" + source(above) + ", " + source(below) + ")"
    } else if name in math-names {
      out += math-names.at(name)
    } else if name in operators {
      out += name
    } else if name in math-ignored {
    } else if t.starts-with(ready) {
      out += t.slice(ready.len())
    } else if name != "" {
      if name.match(regex("^[A-Za-z]")) == none { out += "\\" + name } else {
        warn("readmodel: \\", name, " is not known in maths; its name is printed")
        out += repr(name)
      }
    } else if t.match(regex("^\\d$")) != none {
      // A number as a whole.
      while tokens.at(i, default: "").match(regex("^\\d$")) != none or (
        tokens.at(i, default: "") == "." and tokens.at(i + 1, default: "").match(regex("^\\d$")) != none
      ) {
        t += tokens.at(i)
        i += 1
      }
      out += t
    } else {
      out += if t in ("/", "\"", "#", "&", ",", ";", "`", "@", "$", "|", ":", "\\") { "\\" + t } else { t }
    }
    out += " "
  }
  out
}
#let math-of(tokens, units: (:), quantity-as: none) = {
  let scope = (:)
  let out = ()
  let i = 0
  while i < tokens.len() {
    let t = tokens.at(i)
    i += 1
    if t in quantity-commands {
      let body
      (body, i) = quantity(t, tokens, i, units, quantity-as: quantity-as)
      t = "q" * (scope.len() + 2)
      scope.insert(t, body)
      t = ready + t
    }
    out.push(t)
  }
  eval(math-source(out).trim(), mode: "math", scope: scope)
}
#let math-content(tex, units: (:)) = math-of(tokens-of(tex), units: units)

// ----- Text, for the instruction with a model -----

#let text-styles = (
  "\\textbf": strong, "\\textit": emph, "\\emph": emph, "\\textsl": emph, "\\underline": std.underline, "\\textsc": smallcaps,
  "\\textsuperscript": super, "\\textsubscript": sub,
) + ("\\text", "\\textrm", "\\textnormal", "\\textsf", "\\textup", "\\mbox").map(name => ((name): x => x)).join()
#let text-ignored = (
  "\\noindent", "\\smallskip", "\\medskip", "\\bigskip", "\\centering", "\\relax", "\\ignorespaces", "\\displaystyle", "\\left", "\\right",
)

// The items of a list, each as its tokens.
#let items-of(tokens) = {
  let items = ()
  let depth = 0
  for t in tokens {
    if t in ("\\begin", "{") { depth += 1 } else if t in ("\\end", "}") { depth -= 1 }
    if t == "\\item" and depth == 0 { items.push(()) } else if items != () { items.last().push(t) }
  }
  items
}

// A piece of text.  Space at its ends is markup, so that it vanishes next
// to a list or a displayed formula.
#let running(text) = {
  let text = text.replace(regex("[ \t\n]+"), " ").replace("---", "—").replace("--", "–").replace("``", "“").replace("''", "”")
  let words = text.trim(" ")
  if words == "" { return if text != "" [ ] }
  if text.starts-with(" ") [ ]
  [#words]
  if text.ends-with(" ") [ ]
}

#let text-content(tokens, units: (:), quantity-as: none) = {
  let tokens = text-tokens(tokens)
  let of(tokens) = text-content(tokens, units: units, quantity-as: quantity-as)
  let i = 0
  // Up to a closing $ or \\): (the maths, the token after it).
  let maths(from, close, block) = {
    let end = range(from, tokens.len()).find(j => tokens.at(j) == close)
    if end == none { fail("readmodel: a ", close, " is missing in the instruction") }
    let body = math-of(tokens.slice(from, end), units: units, quantity-as: quantity-as)
    (if block { math.equation(block: true, body.body) } else { body }, end + 1)
  }
  while i < tokens.len() {
    let t = tokens.at(i)
    i += 1
    let piece = []
    if t in ("$", "\\(", "\\[") {
      let twice = t == "$" and tokens.at(i, default: "") == "$"
      (piece, i) = maths(i + int(twice), ("$": "$", "\\(": "\\)", "\\[": "\\]").at(t), twice or t == "\\[")
      if twice { i += 1 }
    } else if t == "{" {
      let inner
      (inner, i) = group(tokens, i - 1)
      piece = of(inner)
    } else if t == "\\texttt" {
      let inner
      (inner, i) = argument(tokens, i)
      piece = raw(plain(inner))
    } else if t in text-styles {
      let inner
      (inner, i) = argument(tokens, i)
      piece = text-styles.at(t)(of(inner))
    } else if t in quantity-commands { (piece, i) = quantity(t, tokens, i, units, quantity-as: quantity-as) } else if t == "\\begin" {
      let (name, inner, next) = environment(tokens, i)
      i = next
      piece = if name in ("itemize", "enumerate", "description") {
        let items = items-of(inner).map(item => {
          let at = skip(item, 0)
          if item.at(at, default: "") != "[" { return (none, of(item)) }
          let (label, next) = group(item, at, open: "[", close: "]")
          (of(label), of(item.slice(next)))
        })
        // Items with a label of their own are terms.
        if items.any(((label, _)) => label != none) {
          let number = 0
          terms(..for (label, body) in items {
            if label == none {
              number += 1
              label = if name == "enumerate" [#number.] else [•]
            }
            (terms.item(label, body),)
          })
        } else {
          (if name == "enumerate" { enum } else { list })(..items.map(array.last))
        }
      } else if name in math-environments { math.equation(block: true, math-of(inner, units: units, quantity-as: quantity-as).body) } else if name == "center" {
        align(center, of(inner))
      } else {
        warn("readmodel: environment ", name, " is not known in an instruction; its text is kept")
        of(inner)
      }
    } else if t in ("\\\\", "\\newline", "\\linebreak") { piece = linebreak() } else if t == "\\par" { piece = parbreak() } else if (
      t in text-ignored or t == "}"
    ) {} else if is-command(t) {
      if t.match(regex("^\\\\[A-Za-z]")) == none { piece = [#t.slice(1)] } else {
        warn("readmodel: ", t, " is not known in an instruction; its text is kept")
      }
    } else {
      piece = for (j, paragraph) in t.split(regex("\\n[ \\t]*\\n\\s*")).enumerate() {
        if j > 0 { parbreak() }
        running(paragraph)
      }
    }
    piece
  }
}

// ----- Commands -----

// "gridx=1, alias={x}, blank" -> keys, a key without a value is true.
#let options(tokens) = {
  let keys = (:)
  let (depth, part, parts) = (0, "", ())
  for t in tokens {
    if t in ("{", "[") { depth += 1 } else if t in ("}", "]") { depth -= 1 }
    if depth == 0 and t.contains(",") {
      let pieces = t.split(",")
      parts.push(part + pieces.first())
      parts += pieces.slice(1, -1)
      part = pieces.last()
    } else { part += t }
  }
  for p in parts + (part,) {
    if blank(p) { continue }
    let at = p.position("=")
    if at == none { keys.insert(p.trim(), true) } else {
      let value = p.slice(at + 1).trim()
      if value.starts-with("{") and value.ends-with("}") { value = value.slice(1, -1) }
      keys.insert(p.slice(0, at).trim(), value)
    }
  }
  keys
}

#let truth(x) = x in (true, "true", "")
#let model-settings(keys) = {
  for (key, value) in keys {
    if key in ("angles", "method") { ((key): value) } else if key == "maxiter" { (maxiter: int(value)) }
  }
}

// Every model in a LaTeX text: prefix -> (settings, declarations).
#let models-in(tex) = {
  let tokens = tokens-of(without-comments(tex))
  let models = (:)
  let defaults = (:) // of \numodelsetup
  let now = none
  let units = (:) // of the document's own: name -> symbol

  // The units in a macro form that siunitx does not know: name -> symbol.
  let own-units(tex, units) = {
    for m in tex.matches(regex("\\\\([A-Za-z]+)")) {
      let name = m.captures.first()
      if name in units { ((name): units.at(name)) } else if name not in unit-words and single-unit(name) == none { ((name): name) }
    }
  }

  // An expression without the prefix of the model.
  let expression(tex, prefix) = {
    tex.replace(regex("\\\\([A-Za-z]+)(\\s*)([),^_]?)"), m => {
      let (name, gap, next) = m.captures
      if name.starts-with(prefix) and name.len() > prefix.len() {
        name.slice(prefix.len()) + if next != "" { next } else { " " }
      } else {
        fail("readmodel: \\", name, " in \"", tex, "\" is no variable of model ", prefix, "; give its value")
      }
    }).trim()
  }
  let i = 0
  while i < tokens.len() {
    let t = tokens.at(i)
    i += 1
    let known = (
      "\\newmodelprefix": 1, "\\switchmodelprefix": 1, "\\mvar": 6, "\\mrule": 2, "\\mruletext": 1, "\\mstop": 1,
      "\\mremoverule": 1, "\\copymodel": 2, "\\mprovideunit": 2, "\\DeclareSIUnit": 2, "\\numodelsetup": 1,
      "\\usepackage": 1, "\\begin": 1,
    )
    if t not in known { continue }
    let start = i
    i = skip(tokens, i)
    let star = tokens.at(i, default: "") == "*"
    if star { i = skip(tokens, i + 1) }
    let keys = (:)
    if tokens.at(i, default: "") == "[" {
      let inner
      (inner, i) = group(tokens, i, open: "[", close: "]")
      keys = options(inner)
    }
    if t == "\\begin" {
      let name
      (name, i) = argument(tokens, i)
      if name.join() != "modelinstruction" { continue }
      i = skip(tokens, i)
      if tokens.at(i, default: "") == "[" {
        let inner
        (inner, i) = group(tokens, i, open: "[", close: "]")
        keys = options(inner)
      }
      let end = range(i, tokens.len()).find(j => tokens.at(j) == "\\end" and tokens.at(j + 2, default: "") == "modelinstruction")
      if end == none { fail("readmodel: \\end{modelinstruction} is missing") }
      let body = tokens.slice(i, end)
      let trimmed = tokens-of(body.join(default: "").trim())
      let target = keys.at("prefix", default: now)
      if target in models {
        models.at(target).declarations.push((kind: "instruction", body: text-content(trimmed, units: units), tex: trimmed.join(default: ""), units: units))
      }
      i = end
      continue
    }
    let args = ()
    for _ in range(known.at(t)) {
      let arg
      (arg, i) = argument(tokens, i)
      args.push(arg.join(default: ""))
    }
    let prefix = keys.at("prefix", default: now)
    if t in ("\\mprovideunit", "\\DeclareSIUnit") { units.insert(args.first().trim("\\"), args.last()) } else if (
      t == "\\numodelsetup"
    ) { defaults += model-settings(options(tokens-of(args.first()))) } else if t == "\\usepackage" {
      if args.first().trim() == "numodel" { defaults += model-settings(keys) }
    } else if t == "\\newmodelprefix" {
      now = args.first()
      models.insert(now, (settings: defaults + model-settings(keys), declarations: ()))
    } else if t == "\\switchmodelprefix" { now = args.first() } else if t == "\\copymodel" {
      let (source, copy) = args
      if source not in models { fail("readmodel: \\copymodel of ", source, ", which is not in this file") }
      let declarations = models.at(source).declarations.filter(d => d.kind != "instruction").map(d => {
        if d.kind == "mvar" and d.name in keys { d + (start: keys.at(d.name)) } else { d }
      })
      for target in if "blank" in keys { keys.blank.split(",") } { declarations.push((kind: "blank", target: target.trim())) }
      models.insert(copy, (settings: models.at(source).settings + model-settings(keys), declarations: declarations))
      now = copy
    } else if prefix == none or prefix not in models {
      fail("readmodel: ", t, "{", args.first(), "} comes before \\newmodelprefix")
    } else {
      let alias = for key in ("alias", "aliasleft", "aliasright") {
        ((key): if key in keys { math-content(keys.at(key), units: units) }, (key + "-tex"): keys.at(key, default: none))
      }
      let place = (before: keys.at("before", default: none), after: keys.at("after", default: none))
      let blank = truth(keys.at("blank", default: false))
      let item = if t == "\\mvar" {
        let (name, symbol, value, unit-tex, digits, type) = args.map(a => a.trim())
        let choice(key) = if keys.at(key, default: "") in ("", true) { auto } else {
          ("true": true, "false": false).at(keys.at(key), default: keys.at(key))
        }
        (
          kind: "mvar", name: name, symbol: math-content(symbol), start: none, unit: unit-of(unit-tex, units),
          digits: if digits.match(regex("^\d+$")) != none { int(digits) } else { 0 }, type: type,
          gridx: keys.at("gridx", default: none), gridy: keys.at("gridy", default: none),
          decimals: if "decimals" in keys { int(keys.decimals) },
          blank: blank, start-format: choice("start-format"),
          cloud: choice("flowarrow-cloud-tip"),
          symbol-tex: symbol, unit-tex: unit-tex, start-tex: value,
          own-units: (:) + own-units(unit-tex, units),
        ) + alias
      } else if t == "\\mrule" {
        (
          kind: "rule", target: args.first().trim(), source: args.last(), multiline: star, blank: blank,
          replace: truth(keys.at("replace", default: false)),
        ) + place + alias
      } else if t == "\\mruletext" { (kind: "text", body: math-content(args.first(), units: units), body-tex: args.first(), replace: false) + place } else if (
        t == "\\mstop"
      ) { (kind: "stop", source: args.first(), blank: blank, star: star) + alias } else { (kind: "remove", target: args.first().trim()) }
      models.at(prefix).declarations.push(item)
      // The names are known now.
      let last = models.at(prefix).declarations.len() - 1
      if t == "\\mvar" and item.start-tex != "" { models.at(prefix).declarations.at(last).start = expression(item.start-tex, prefix) }
      if t in ("\\mrule", "\\mstop") { models.at(prefix).declarations.at(last).source = expression(item.source, prefix) }
    }
  }
  models
}

/// A model from LaTeX:
///   #let ball = readmodel(read("ball.tex"))
///   #let big = readmodel(read("worksheet.tex"), "big")
/// It reads the files of \exportmodel and of the web app Modelleren, and
/// documents that declare their models with plain \mvar, \mrule, \mstop
/// and \copymodel.  Settings such as method: "rk4" can be added.
#let readmodel(source, ..args) = {
  if type(source) != str { fail("readmodel takes the text of a file: readmodel(read(\"ball.tex\"))") }
  let models = models-in(source)
  if models == (:) { fail("readmodel: there is no \\newmodelprefix in this text") }
  let name = args.pos().at(0, default: none)
  if name == none {
    if models.len() > 1 { fail("readmodel: this text has several models; name one of ", models.keys().join(", ")) }
    name = models.keys().first()
  } else if name not in models { fail("readmodel: there is no model ", name, "; this text has ", models.keys().join(", ")) }
  let (settings, declarations) = models.at(name)
  newmodel(name, ..settings, ..args.named(), ..declarations)
}
