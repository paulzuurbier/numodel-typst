// Rule expressions, in the syntax of \fpeval: text -> tokens -> tree.
//
// A model variable is written with its name in the model, "V + G * Dt".
// Nodes of the tree:
//   (k: "num", s: "1.5e-3")   (k: "var", s: "V")   (k: "const", s: "pi")
//   (k: "call", s: "sin", args: (...))   (k: "paren", e: ...)
//   (k: "neg", e: ...), also "pos" and "not"
//   (k: "bin", op: "+", a: ..., b: ..., juxt: false)
//   (k: "tern", c: ..., a: ..., b: ...)          c ? a : b

#let fail(..message) = assert(false, message: "numodel: " + message.pos().join())

// Name -> the numbers of arguments it can have; none is any number.
#let functions = {
  let one = (
    "abs", "sign", "sqrt", "exp", "ln", "fact", "logb",
    "sin", "cos", "tan", "cot", "csc", "sec",
    "sind", "cosd", "tand", "cotd", "cscd", "secd",
    "asin", "acos", "acsc", "asec", "asind", "acosd", "acscd", "asecd",
  )
  for name in one { ((name): (1,)) }
  for name in ("round", "trunc", "ceil", "floor", "atan", "atand", "acot", "acotd") {
    ((name): (1, 2))
  }
  (min: none, max: none, rand: (0,), randint: (1, 2))
}
#let constants = ("pi", "deg", "inf", "nan", "true", "false")
#let reserved = functions.keys() + constants

// Signs that say the same: those of a printed formula, and ** for ^.
#let same-operator = (
  "≤": "<=", "⩽": "<=", "≥": ">=", "⩾": ">=", "≠": "!=",
  "·": "*", "⋅": "*", "×": "*", "\u{2212}": "-", "**": "^",
)

#let token-pattern = regex(
  "(\\s*)(?:((?:\\d+\\.?\\d*|\\.\\d+)(?:[eE][+-]?\\d+)?)" // 1.5e-3
    + "|([\\p{L}_][\\p{L}\\p{N}_]*)" // a name
    + "|(<=|>=|!=|==|&&|\\|\\||\\*\\*|\\S))", // one of the operators
)
#let operators = (
  "+", "-", "*", "/", "^", "<", ">", "<=", ">=", "=", "==", "!=", "&&", "||",
  "!", "?", ":",
)

// The tokens of an expression: arrays of (t, s, gap), with t one of num,
// var, const, fn, (, ), "," and op, and gap whether a space came before
// it.  `names` are the variables of the model, `where` says in an error
// which rule it is.
#let tokenize(expr, names, where) = {
  let expr = expr.trim()
  let error(..message) = fail(where, ": ", ..message, "\n  ", expr)
  let matches = expr.matches(token-pattern)
  for (i, m) in matches.enumerate() {
    let (gap, number, name, sign) = m.captures
    let (t, s) = if number != none {
      ("num", number)
    } else if name != none {
      let call = matches.at(i + 1, default: (captures: (none,) * 4)).captures.last() == "("
      if name in names {
        ("var", name)
      } else if name in functions {
        if not call { error("write ", name, "(...), with parentheses") }
        ("fn", name)
      } else if name in constants {
        ("const", name)
      } else if call {
        error("unknown function \"", name, "\"")
      } else {
        error("\"", name, "\" is not a variable of this model")
      }
    } else {
      let sign = same-operator.at(sign, default: sign)
      if sign in ("(", "{") { ("(", sign) } else if sign in (")", "}") { (")", sign) } else if (
        sign == ","
      ) { (",", ",") } else if sign in operators { ("op", sign) } else {
        error("\"", sign, "\" has no meaning in an expression")
      }
    }
    ((t: t, s: s, gap: gap != ""),)
  }
}

// How tightly an operator binds; 2 pi is one factor, as in l3fp: 1/2pi is
// 1/(2pi).  Next to a variable or a parenthesis a missing sign is an
// ordinary *.
#let binding = (
  "?": 1, "||": 2, "&&": 3,
  "<": 4, ">": 4, "<=": 4, ">=": 4, "=": 4, "==": 4, "!=": 4,
  "+": 5, "-": 5, "*": 6, "/": 6, "tight": 7, "sign": 8, "^": 9,
)

// A token in a message.
#let shown(tk) = if tk.t == "end" { "the end" } else { "\"" + tk.s + "\"" }
#let unexpected(tk) = {
  shown(tk) + " is not expected here"
  if tk.t == "," { "; write a decimal number with a point" }
}

// The expression from token `at` on that binds tighter than `power`:
// (tree, the token after it).
#let parse-at(tokens, at, power, error) = {
  let end = (t: "end", s: "")
  let token(i) = tokens.at(i, default: end)
  // Past a closing parenthesis.
  let close(i) = {
    if token(i).t != ")" { error("a \")\" is missing before ", shown(token(i))) }
    i + 1
  }

  let tk = token(at)
  let tree
  at += 1
  if tk.t in ("num", "var", "const") {
    tree = (k: tk.t, s: tk.s)
  } else if tk.t == "fn" {
    let args = ()
    at += 1
    while token(at).t != ")" {
      let (arg, next) = parse-at(tokens, at, 0, error)
      args.push(arg)
      at = next
      if token(at).t == "," { at += 1 } else { break }
    }
    at = close(at)
    let allowed = functions.at(tk.s)
    if if allowed == none { args == () } else { args.len() not in allowed } {
      error(tk.s, "() cannot have ", str(args.len()), " arguments")
    }
    tree = (k: "call", s: tk.s, args: args)
  } else if tk.t == "(" {
    let (inner, next) = parse-at(tokens, at, 0, error)
    at = close(next)
    tree = (k: "paren", e: inner)
  } else if tk.s in ("-", "+", "!") {
    let (operand, next) = parse-at(tokens, at, binding.sign, error)
    at = next
    tree = (k: ("-": "neg", "+": "pos", "!": "not").at(tk.s), e: operand)
  } else {
    error(unexpected(tk))
  }

  while true {
    let tk = token(at)
    let op = tk.s
    let juxt = tk.t in ("num", "var", "const", "fn", "(")
    if juxt {
      let bare = ("num", "const", "fn")
      op = if tokens.at(at - 1).t in bare and tk.t in bare { "tight" } else { "*" }
    } else if tk.t != "op" or op not in binding { break }
    let strength = binding.at(op)
    if strength <= power { break }
    if not juxt { at += 1 }
    if op == "?" {
      let (yes, next) = parse-at(tokens, at, 0, error)
      if token(next).s != ":" { error("after \"?\" a \":\" is missing before ", shown(token(next))) }
      let (no, next) = parse-at(tokens, next + 1, strength - 1, error)
      at = next
      tree = (k: "tern", c: tree, a: yes, b: no)
    } else {
      // a^b^c is a^(b^c), a - b - c is (a - b) - c.
      let (right, next) = parse-at(tokens, at, if op == "^" { strength - 1 } else { strength }, error)
      at = next
      tree = (k: "bin", op: if op == "tight" { "*" } else { op }, a: tree, b: right, juxt: juxt)
      if op == "tight" { tree.tight = true }
    }
  }
  (tree, at)
}

// The tree of a list of tokens.
#let parse(tokens, expr, where) = {
  let error(..message) = fail(where, ": ", ..message, "\n  ", expr)
  let (tree, at) = parse-at(tokens, 0, 0, error)
  if at < tokens.len() { error(unexpected(tokens.at(at))) }
  tree
}

// The names of the variables in a tree.
#let variables-of(tree) = {
  if tree.k == "var" { return (tree.s,) }
  let names = ()
  for part in ("c", "a", "b", "e") {
    if part in tree { names += variables-of(tree.at(part)) }
  }
  for arg in tree.at("args", default: ()) { names += variables-of(arg) }
  names.dedup()
}

// How strongly a tree holds together: a sum is less than a product.
#let strength(tree) = {
  if tree.k == "bin" { binding.at(if "tight" in tree { "tight" } else { tree.op }) } else if (
    tree.k in ("neg", "pos", "not")
  ) { binding.sign } else if tree.k == "tern" { 0 } else { 100 }
}

// A tree without the parentheses around the whole.
#let bare(tree) = {
  while tree.k == "paren" { tree = tree.e }
  tree
}

// A tree as text again, with the spaces of a well typed expression.
#let source(tree) = {
  let k = tree.k
  if k in ("num", "const", "var") { return tree.s }
  if k == "paren" { return "(" + source(tree.e) + ")" }
  if k == "neg" { return "-" + source(tree.e) }
  if k == "pos" { return "+" + source(tree.e) }
  if k == "not" { return "!" + source(tree.e) }
  if k == "tern" {
    return source(tree.c) + " ? " + source(tree.a) + " : " + source(tree.b)
  }
  if k == "call" {
    let args = ()
    for arg in tree.args { args.push(source(arg)) }
    return tree.s + "(" + args.join(", ") + ")"
  }
  let op = if tree.juxt { " " } else if tree.op in ("^", "/") { tree.op } else { " " + tree.op + " " }
  source(tree.a) + op + source(tree.b)
}
