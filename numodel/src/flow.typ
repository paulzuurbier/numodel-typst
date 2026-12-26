// Which variable is the valve of which flow: read from the rules.
//
// A stock rule S := S + a*dt - b*dt is a sum of terms.  Without S itself
// every term is a flow: a plus sign an inflow, a minus sign an outflow.
// Its valve is the variable in the term, or an unnamed one when the term
// has several (k*N*dt) or none (0.5*dt).  A term that leaves one stock
// and enters another is one flow between the two.
//
// Terms are compared as they were typed, so 2*P*dt and 3*P*dt are not the
// same flow.  This is classify_flows of numodel.lua, on tokens.

// Name of the valve of a between-flow without a variable of its own.
#let unnamed(stock) = stock + ":ub"
#let is-unnamed(valve) = valve.ends-with(":ub")

#let opens(tk) = tk.t in ("(", "fn")
#let same(tokens) = tokens.map(tk => tk.s).join(" ")

// The nesting of parentheses in front of every token.
#let depths(tokens) = {
  let depth = 0
  for tk in tokens {
    if tk.t == ")" { depth -= 1 }
    (depth,)
    if tk.t == "(" { depth += 1 }
  }
}

// The terms of a sum: (sign, tokens), sign "+" or "-".  Only a sign
// between two terms divides them: in -F*dt and in k * -F*dt it is the sign
// of the term, in T^-2 it belongs to the power.
#let terms(tokens) = {
  let (sign, term, result) = ("+", (), ())
  for (depth, tk) in depths(tokens).zip(tokens) {
    let last = if term == () { "*" } else { term.last().s }
    if tk.s not in ("+", "-") or depth > 0 or last == "^" { term.push(tk) } else if last in ("*", "/") {
      if tk.s == "-" { sign = if sign == "+" { "-" } else { "+" } }
    } else {
      result.push((sign: sign, tokens: term))
      (sign, term) = (tk.s, ())
    }
  }
  if term != () { result.push((sign: sign, tokens: term)) }
  result
}

// (A - B)*C is an inflow A*C and an outflow B*C.  Only the parentheses of
// a difference are worked out, and only when they are the only ones and a
// factor of the term.  Those of sin(A - B), C/(A - B) and (A - B)^2 are
// not, and (A - B > 0) is no difference.
#let distributed(term) = {
  let tokens = term.tokens
  let open = tokens.position(tk => tk.t == "(" and tk.s == "(")
  if open == none { return (term,) }
  let depth = depths(tokens)
  let close = range(open + 1, tokens.len()).find(i => tokens.at(i).t == ")" and depth.at(i) == depth.at(open))
  let (before, inside, after) = (tokens.slice(0, open), tokens.slice(open + 1, close), tokens.slice(close + 1))
  if before != () and (before.last().t == "fn" or before.last().s in ("/", "^")) { return (term,) }
  if after != () and after.first().s == "^" { return (term,) }
  if inside.any(tk => tk.s in ("<", ">", "<=", ">=", "=", "==", "!=", "&&", "||", "!", "?")) { return (term,) }
  let inner = terms(inside)
  if inner.map(t => t.sign).dedup().len() < 2 or after.any(tk => tk.t == "(") { return (term,) }
  inner.map(part => (
    sign: if part.sign == term.sign { "+" } else { "-" },
    tokens: before + part.tokens + after,
  ))
}

// The branches of a conditional c ? a : b, without the conditions.
#let branches(tokens) = {
  let depth = depths(tokens)
  let top(i, sign) = depth.at(i) == 0 and tokens.at(i).s == sign
  let question = range(tokens.len()).find(i => top(i, "?"))
  if question == none { return (tokens,) }
  let open = 1
  for i in range(question + 1, tokens.len()) {
    if top(i, "?") { open += 1 } else if top(i, ":") {
      open -= 1
      if open == 0 {
        return branches(tokens.slice(question + 1, i)) + branches(tokens.slice(i + 1))
      }
    }
  }
}

// `vars` has the variables in the order of declaration, name -> (type,
// step), with step for the time step; `rules` are (target, tokens).
//
// The answer, in maps from stock to valve or from valve to stock:
//   inflow, outflow               the valve of a stock
//   valve-for, outvalve-for       the stock of a valve
//   extra-targets, extra-sources  more stocks that share this valve
//   between-valve, between-target the stocks before and after a valve
//   phantom-valve, phantom-outvalve
//                                 an unnamed valve beside a stock: the
//                                 variables it depends on
//   unnamed-between               the variables of an unnamed valve
//                                 between two stocks
//   second-in, second-out         the valve of a second flow of a stock,
//                                 "S:sv" and "S:so" when it has no name;
//                                 one of them goes above the stock
#let classify(vars, rules) = {
  let flows = (
    inflow: (:), outflow: (:), valve-for: (:), outvalve-for: (:),
    extra-targets: (:), extra-sources: (:), between-valve: (:), between-target: (:),
    phantom-valve: (:), phantom-outvalve: (:), unnamed-between: (:),
    second-in: (:), second-out: (:),
  )
  let names = vars.keys()
  let is-stock(name) = vars.at(name).type == "stock"
  // The variables of a term, without the time and the time step.
  let used(tokens) = {
    let here = tokens.filter(tk => tk.t == "var").map(tk => tk.s)
    names.filter(name => name in here and vars.at(name).type != "system" and not vars.at(name).step)
  }
  let itself(term, stock) = term.sign == "+" and term.tokens.len() == 1 and term.tokens.first().s == stock

  // The terms of every stock rule, those of all branches together.  With
  // several rules for a stock the last one counts; an earlier one, such as
  // h := 110, can only give it an unnamed valve.
  let raw = (:)
  let earlier = (:)
  for (target, tokens) in rules {
    if is-stock(target) {
      let list = branches(tokens).map(terms).join(default: ())
      earlier.insert(target, earlier.at(target, default: ()) + raw.at(target, default: ()))
      raw.insert(target, list.filter(t => not itself(t, target)).map(t => t + (key: same(t.tokens))))
    }
  }

  // A term that recurs with the opposite sign in the rule of another stock
  // is one flow between them, compared before parentheses are worked out.
  // A term with one variable that is no stock is a named flow; see below.
  let pairs = ()
  let taken = (:) // stock -> the positions of its terms in a pair
  let paired = (:) // stock -> those terms, "+..." or "-..."
  let take(map, stock, item) = map + ((stock): map.at(stock, default: ()) + (item,))
  for source in names.filter(name => name in raw) {
    for (j, out) in raw.at(source).enumerate() {
      let list = used(out.tokens)
      if out.sign != "-" or j in taken.at(source, default: ()) or (list.len() == 1 and not is-stock(list.first())) { continue }
      let found = false
      for target in names.filter(name => name != source and name in raw) {
        for (i, into) in raw.at(target).enumerate() {
          if found or into.sign != "+" or into.key != out.key or i in taken.at(target, default: ()) { continue }
          found = true
          taken = take(take(taken, source, j), target, i)
          paired = take(take(paired, source, "-" + out.key), target, "+" + into.key)
          pairs.push((source: source, target: target, list: list))
        }
      }
    }
  }

  // The other terms: inflows and outflows with one variable, and lists of
  // variables for an unnamed valve (the last term counts).
  let (inflows, outflows) = ((:), (:))
  let (unnamed-in, unnamed-out) = ((:), (:))
  for (stock, list) in raw {
    let (into, out) = ((), ())
    let old = earlier.at(stock)
    for (i, term) in (old + list).enumerate() {
      if term.sign + term.key in paired.at(stock, default: ()) { continue }
      for part in distributed(term) {
        if itself(part, stock) { continue }
        let list = used(part.tokens)
        let plus = part.sign == "+"
        if list.len() == 1 and list.first() != stock {
          if i < old.len() { continue }
          let flow = (key: same(part.tokens), valve: list.first())
          if plus { into.push(flow) } else { out.push(flow) }
        } else if plus { unnamed-in.insert(stock, list) } else { unnamed-out.insert(stock, list) }
      }
    }
    // In one branch in, in another out: then it is an inflow.
    inflows.insert(stock, into.dedup())
    outflows.insert(stock, out.dedup().filter(flow => flow not in into))
  }

  // Inflows.  The value of a stock sets the rate of an unnamed valve.
  for stock in names.filter(name => name in inflows) {
    for (key, valve) in inflows.at(stock) {
      flows.inflow.insert(stock, valve)
      if is-stock(valve) { flows.phantom-valve.insert(stock, (valve,)) } else if flows.valve-for.at(valve, default: stock) != stock {
        flows.extra-targets = take(flows.extra-targets, valve, stock)
        flows.extra-targets.at(valve) = flows.extra-targets.at(valve).dedup()
      } else { flows.valve-for.insert(valve, stock) }
    }
  }

  // Outflows.
  for stock in names.filter(name => name in outflows) {
    for (key, valve) in outflows.at(stock) {
      if is-stock(valve) {
        flows.phantom-outvalve.insert(stock, (valve,))
        continue
      }
      // Does that stock have an inflow with this very term?
      let enters(target) = (key: key, valve: valve) in inflows.at(target, default: ())
      let target = flows.valve-for.at(valve, default: none)
      let source = flows.between-valve.at(valve, default: none)
      if target != none and target != stock and enters(target) {
        flows.outflow.insert(stock, valve)
        flows.between-valve.insert(valve, stock)
        flows.between-target.insert(valve, target)
        let _ = flows.valve-for.remove(valve)
      } else if target != none or (
        source != none and source != stock and not enters(flows.between-target.at(valve))
      ) {
        // The variable is the valve of another flow already, with another
        // factor: an unnamed valve with an arrow from it.
        flows.phantom-outvalve.insert(stock, (valve,))
      } else {
        flows.outflow.insert(stock, valve)
        if source != none and source != stock {
          flows.extra-sources = take(flows.extra-sources, valve, stock)
        } else {
          // A shared outflow: the valve comes after the last of its stocks.
          let previous = flows.outvalve-for.at(valve, default: stock)
          if previous != stock and previous not in flows.extra-sources.at(valve, default: ()) {
            flows.extra-sources = take(flows.extra-sources, valve, previous)
          }
          flows.outvalve-for.insert(valve, stock)
        }
      }
    }
  }

  // Which valve stands where: a stock has one inflow valve on its left and
  // one outflow valve on its right.  A flow between two stocks comes first,
  // so that a chain of stocks stays one straight pipe, then the last of the
  // other named flows, then one without a name.  The next one is the second
  // flow, which goes above the stock; any others are left out.
  let named(list, stock, link-of, valve-of) = {
    let of(map) = list.map(flow => flow.valve).filter(valve => map.at(valve, default: none) == stock).rev().dedup().rev()
    let links = of(link-of)
    (links: links, loose: of(valve-of).filter(valve => valve not in links), link: none)
  }
  let (into, out) = ((:), (:))
  for stock in names {
    into.insert(stock, named(inflows.at(stock, default: ()), stock, flows.between-target, flows.valve-for))
    out.insert(stock, named(outflows.at(stock, default: ()), stock, flows.between-valve, flows.outvalve-for))
  }
  // The link on the side of a stock is on the side of the other stock too:
  // first the ones that are the last of both rules.  Then as many more as
  // possible, for the longest chains: when a target is taken, its source
  // tries another one.  A term in the rules of two stocks is a link as well,
  // one for each source.  The other links run over the row; see `arrange`.
  let last-of-both = names.map(stock => into.at(stock).links.last(default: none)).filter(valve => (
    valve != none and out.at(flows.between-valve.at(valve)).links.last() == valve
  ))
  let chosen = (:) // target -> its link
  for valve in last-of-both { chosen.insert(flows.between-target.at(valve), valve) }
  // Returns (found, seen, chosen).
  let find-target(source, seen, chosen) = {
    for valve in out.at(source).links.rev() {
      let target = flows.between-target.at(valve)
      if target in seen { continue }
      seen.push(target)
      let found = target not in chosen
      if not found { (found, seen, chosen) = find-target(flows.between-valve.at(chosen.at(target)), seen, chosen) }
      if found { return (true, seen, chosen + ((target): valve)) }
    }
    (false, seen, chosen)
  }
  for source in names {
    if not chosen.values().any(valve => flows.between-valve.at(valve) == source) {
      chosen = find-target(source, (), chosen).last()
    }
  }
  for (target, valve) in chosen {
    into.at(target).link = valve
    out.at(flows.between-valve.at(valve)).link = valve
  }
  for (source, target, list) in pairs {
    let id = unnamed(source)
    if id not in flows.unnamed-between {
      flows.unnamed-between.insert(id, list)
      flows.between-valve.insert(id, source)
      flows.between-target.insert(id, target)
      into.at(target).links.push(id)
      out.at(source).links.push(id)
      if into.at(target).link == none and out.at(source).link == none {
        into.at(target).link = id
        out.at(source).link = id
      }
    } else {
      if target not in unnamed-in { unnamed-in.insert(target, list) }
      if source not in unnamed-out { unnamed-out.insert(source, list) }
    }
  }
  for stock in names {
    let (links, loose, link) = into.at(stock)
    let rate = flows.phantom-valve.remove(stock, default: unnamed-in.at(stock, default: none))
    if link == none and loose != () { link = loose.pop() }
    if link == none and links != () { flows.inflow.insert(stock, links.last()) }
    if link != none {
      flows.inflow.insert(stock, link)
      if loose != () {
        flows.second-in.insert(stock, loose.last())
        rate = none
      } else if rate != none { flows.second-in.insert(stock, stock + ":sv") }
    }
    if rate != none { flows.phantom-valve.insert(stock, rate) }

    let (links, loose, link) = out.at(stock)
    let rate = flows.phantom-outvalve.remove(stock, default: unnamed-out.at(stock, default: none))
    if link == none and loose != () { link = loose.pop() }
    if link == none and links != () { flows.outflow.insert(stock, links.last()) }
    if link != none {
      flows.outflow.insert(stock, link)
      if loose != () {
        flows.second-out.insert(stock, loose.last())
        rate = none
      } else if rate != none { flows.second-out.insert(stock, stock + ":so") }
    }
    if rate != none { flows.phantom-outvalve.insert(stock, rate) }
  }
  flows
}
