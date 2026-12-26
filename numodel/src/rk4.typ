// From step-by-step rules to differential equations, for method: "rk4".
//
// The rules stay as typed, X := X + rate * dt.  For Runge-Kutta they are
// read as the equations dX/dt = rate behind them.  Only a model that is a
// system of differential equations will do; `analyse` says in plain words
// why another one is not.

#import "expr.typ": bare, source, strength, variables-of

// Remove one factor dt from a product: a*dt/m -> a/m, dt -> 1.  None when
// the tree is no such product.
#let without-dt(tree, dt) = {
  if tree.k == "var" and tree.s == dt { return (k: "num", s: "1") }
  let one(t) = t.k == "num" and t.s == "1"
  if tree.k == "paren" {
    let inner = without-dt(tree.e, dt)
    if inner != none { (k: "paren", e: inner) }
  } else if tree.k == "bin" and tree.op == "*" {
    for (part, other) in (("a", "b"), ("b", "a")) {
      let rest = without-dt(tree.at(part), dt)
      if rest == none { continue }
      return if one(rest) { tree.at(other) } else { tree + ((part): rest) }
    }
  } else if tree.k == "bin" and tree.op == "/" {
    let above = without-dt(tree.a, dt)
    if above != none { tree + (a: above) }
  }
}

// The terms of a sum, with their signs.
#let terms-of(tree, sign) = {
  let sum(t) = t.k == "bin" and t.op in ("+", "-")
  if sum(tree) {
    terms-of(tree.a, sign) + terms-of(tree.b, if tree.op == "-" { -sign } else { sign })
  } else if tree.k == "paren" and sum(tree.e) { terms-of(tree.e, sign) } else if (
    tree.k == "neg"
  ) { terms-of(tree.e, -sign) } else if tree.k == "pos" { terms-of(tree.e, sign) } else {
    ((tree: tree, sign: sign),)
  }
}

// A stock rule X + a*dt - b*dt split into its rates (sign, tree), or
// (why: "self", "dt" or "nodt", term: the term concerned).
#let flow-terms(tree, target, dt) = {
  let itself = 0
  let rates = ()
  for (tree: t, sign) in terms-of(tree, 1) {
    if t.k == "var" and t.s == target {
      if sign != 1 { return (why: "self", term: t) }
      itself += 1
      continue
    }
    let used = variables-of(t)
    let rate = without-dt(t, dt)
    if rate == none {
      return (why: if target in used { "self" } else if dt in used { "dt" } else { "nodt" }, term: t)
    }
    if dt in variables-of(rate) { return (why: "dt", term: t) }
    // -a*dt is (-a)*dt: the minus belongs to the sign.
    while rate.k in ("neg", "paren") {
      if rate.k == "neg" { sign = -sign }
      rate = rate.e
    }
    rates.push((sign: sign, tree: rate))
  }
  if itself != 1 { return (why: "self", term: tree) }
  (rates: rates)
}

// The rates as one tree: a - b + c.
#let join-terms(rates) = {
  if rates == () { return (k: "num", s: "0") }
  let sum = none
  for (sign, tree) in rates {
    if (strength(tree) <= 5 or tree.k == "not") and (rates.len() > 1 or sign < 0) {
      tree = (k: "paren", e: tree)
    }
    sum = if sum == none {
      if sign < 0 { (k: "neg", e: tree) } else { tree }
    } else {
      (k: "bin", op: if sign < 0 { "-" } else { "+" }, a: sum, b: tree, juxt: false)
    }
  }
  sum
}

// The differential equations behind the rules.  `types` has the type of
// every variable, in the order of declaration; `rules` are pairs of a
// target and a tree.  Returns (system, problems, notes), where the system
// is (time, dt, stocks, aux), with aux in the order of the dependencies,
// or none when there are problems.
#let analyse(types, rules) = {
  let problems = ()
  let notes = ()
  let about(name) = "rule for " + name + ": "

  let tree = (:)
  for (name, rule) in rules {
    if name in tree {
      problems.push(about(name) + "it has more than one rule. With RK4 every variable has one equation; combine them")
    } else { tree.insert(name, bare(rule)) }
  }
  let order = tree.keys()
  let refs = tree.pairs().map(((name, t)) => ((name): variables-of(t))).join()
  if refs == none { refs = (:) }

  // The time, t := t + dt, a variable of type system.
  let (time, dt, almost) = (none, none, none)
  for name in order {
    if time != none or name not in refs.at(name) or types.at(name) != "system" { continue }
    let others = refs.at(name).filter(x => x != name)
    if others.len() == 1 {
      let rates = flow-terms(tree.at(name), name, others.first()).at("rates", default: ())
      if rates.len() == 1 {
        let (sign, tree: rate) = rates.first()
        if sign == 1 and rate.k == "num" and float(rate.s) == 1 { (time, dt) = (name, others.first()) }
      }
    }
    if almost == none { almost = name }
  }
  if time == none {
    problems.push(if almost != none {
      about(almost) + "'" + source(tree.at(almost)) + "' is not of the form " + almost + " + dt, with dt a variable for the time step. RK4 needs that variable: declare it with mvar and use it in the rules of all stocks"
    } else {
      "there is no rule for the time of the form t + dt, with t a variable of type system and dt a variable for the time step"
    })
    return (none, problems, notes)
  }
  if dt in tree { problems.push(about(dt) + "the time step must be constant") }

  // The rate of a stock, per branch of a conditional: (tree or none,
  // problem or none).
  let jump = " This is a jump, not a rate of change"
  let rate-of(rate-of, name, t, branch) = {
    let t = bare(t)
    if t.k == "tern" {
      let (a, problem) = rate-of(rate-of, name, t.a, true)
      if a == none { return (none, problem) }
      let (b, problem) = rate-of(rate-of, name, t.b, true)
      return if b == none { (none, problem) } else { (t + (a: a, b: b), none) }
    }
    let result = flow-terms(t, name, dt)
    if "rates" in result { return (join-terms(result.rates), none) }
    let (why, term) = result
    let used = variables-of(t)
    let text = if branch and dt not in used and (why == "self" or name not in used) {
      "one branch sets " + name + " to '" + source(t) + "' at once." + jump + " (an event such as a bounce or a reset)"
    } else if why == "self" {
      "'" + source(t) + "' is not of the form " + name + " + rate*" + dt + ". Write it as " + name + " plus or minus terms that each have the factor " + dt
    } else if why == "dt" {
      "in the term '" + source(term) + "' the time step is not a single factor " + dt + ". Give the rate of change only; RK4 takes care of the change of the rate within a step"
    } else if term.k == "var" and dt in refs.at(term.s, default: ()) {
      term.s + " is the change during one step ('" + source(tree.at(term.s)) + "'). Leave out " + term.s + " and write the rate itself times " + dt + " in the rule for " + name
    } else {
      "the term '" + source(term) + "' has no factor " + dt + ", so it is added in every step, however small the step is." + jump
    }
    (none, about(name) + text)
  }

  // Stocks (their rule refers to themselves) and auxiliaries.
  let stocks = ()
  let aux = ()
  for name in order {
    if name in (time, dt) { continue }
    if name not in refs.at(name) {
      aux.push(name)
      continue
    }
    let (rate, problem) = rate-of(rate-of, name, tree.at(name), false)
    if problem != none { problems.push(problem) } else if dt in variables-of(rate) {
      problems.push(about(name) + "the condition or rate uses the time step " + dt)
    } else { stocks.push((name, rate)) }
  }
  // The change during one step is reported once, at its stock.
  let blamed = problems.join("\n")
  for name in aux {
    if dt in refs.at(name) and (blamed == none or not blamed.contains(": " + name + " is the change during")) {
      problems.push(about(name) + "it uses the time step " + dt + ". With RK4 only the rules of the stocks do; a change per step or a difference with the previous step does not exist")
    }
  }

  // Auxiliaries in the order of their dependencies: each after those it
  // needs, those in the order of the rules.
  let sorted = ()
  let visit(visit, name, path, done) = {
    if name in done { return (done, none) }
    if name in path { return (done, path.slice(path.position(x => x == name)) + (name,)) }
    for x in aux.filter(x => x in refs.at(name)) {
      let circle
      (done, circle) = visit(visit, x, path + (name,), done)
      if circle != none { return (done, circle) }
    }
    (done + (name,), none)
  }
  for name in aux {
    let circle
    (sorted, circle) = visit(visit, name, (), sorted)
    if circle != none {
      problems.push("the rules for " + circle.join(" -> ") + " need each other's value. In a computation step by step that is the value of the previous step; with RK4 there is no such value")
      break
    }
  }

  // "V_old := V" before the rule of V, used after it: the step-by-step way
  // to remember a value.  With RK4 it is simply equal to V.
  let position(name) = order.position(x => x == name)
  for name in aux {
    let t = tree.at(name)
    if t.k != "var" or t.s == time or t.s not in refs.at(t.s, default: ()) or position(name) > position(t.s) { continue }
    let user = order.find(x => position(x) > position(t.s) and name in refs.at(x) and t.s in refs.at(x))
    if user != none {
      notes.push(name + " is always equal to " + t.s + " with RK4, also in the rule for " + user + "; it does not hold the value of the previous step")
    }
  }
  if stocks == () and problems == () {
    notes.push("there is no stock, so RK4 and Euler give the same results")
  }
  if problems != () { return (none, problems, notes) }
  let system = (time: time, dt: dt, stocks: stocks, aux: sorted.map(name => (name, tree.at(name))))
  (system, problems, notes)
}
