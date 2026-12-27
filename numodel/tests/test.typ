// Regression tests.  They pass when this file compiles, from the folder of
// the bundle:
//   typst compile --root . numodel/tests/test.typ
//
// The sections follow the LaTeX package's testfiles, m001 ... m019, and
// the expected values are those of its .tlg files.  What must give an
// error is in errors.typ.

#import "../lib.typ": *
#import "../src/display.typ": assignment, formula, rewrite
#import "../src/expr.typ": parse, tokenize
#import "../src/flow.typ": classify
#import "../src/latex.typ": math-content, plain, text-content, tokens-of
#import "../src/layout.typ": arrange, causal-arrows
#import "../src/number.typ": as-typed, rounded, shown-value
#import "../src/plaintext.typ": letters, plain-name, plain-unit
#import "../src/rk4.typ": analyse
#import "../src/setup.typ": current, settings
#import "../src/value.typ": prefixed-content, start-content
#import "../src/words.typ": EN, NL
#import "../../numodel-plot/src/unit.typ": parse-unit

#let equal(got, expected, ..about) = assert.eq(
  got, expected, message: about.pos().map(repr).join(" ") + ": " + repr(got) + " instead of " + repr(expected),
)
// Within the ten to twelve figures of a .tlg file.
#let close(got, expected, ..about) = assert(
  calc.abs(got - expected) <= 1e-9 * calc.max(1, calc.abs(expected)),
  message: about.pos().map(repr).join(" ") + ": " + repr(got) + " instead of " + repr(expected),
)
#let same-lines(got, expected) = {
  let (a, b) = (got, expected).map(text => text.trim().split("\n"))
  for i in range(calc.max(a.len(), b.len())) { equal(a.at(i, default: none), b.at(i, default: none), i) }
}
// A printed number or formula as plain text.
#let text-of(body) = letters(body).replace("\u{2212}", "-").replace(regex("[\u{2009}\u{a0}\s]+"), " ").trim()

#let ball = newmodel("ball",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.1, "s", 2, "system"),
  mvar("Y", $y$, 100, "m", 2, "stock"),
  mvar("V", $v$, 0, "m/s", 2, "stock"),
  mvar("G", $g$, -9.81, "m/s^2", 2, "constant"),
  mrule("V", "V + G * Dt"),
  mrule("Y", "Y + V * Dt"),
  mrule("T", "T + Dt"),
  mstop("Y <= 0"),
)

= m001 and m003: the text model in both languages

#textmodel(ball)
#textmodel(ball, syntax: "NL")
#context {
  let shown(syntax, source) = {
    let cfg = current((syntax: syntax))
    let vars = ball.numodel.vars
    let tree = parse(tokenize(source, vars.keys(), "test"), source, "test")
    text-of(formula(rewrite(tree, false), vars.pairs().map(((k, v)) => ((k): v.symbol)).join(), cfg)).replace(" ", "")
  }
  equal(shown("EN", "V + G * 0.25"), "v+g⋅0.25")
  equal(shown("NL", "V + G * 0.25"), "v+g⋅0,25")
  equal(shown("NL", "min(V, 2.5) >= 0 && !(Y > 3)"), "Min(v;2,5)⩾0ENNIET(y>3)")

  // The rows of a rule, each with the number of conditions around it.
  let rows(syntax, source, multiline) = {
    let symbols = ball.numodel.vars.pairs().map(((k, v)) => ((k): v.symbol)).join()
    let tree = rewrite(parse(tokenize(source, symbols.keys(), "test"), source, "test"), false)
    assignment($g$, tree, symbols, current((syntax: syntax)), rows: multiline).map(((level, body)) => (
      level, text-of(body).replace(" ", ""),
    ))
  }
  let nested = "Y > 5 && !(V < 2) ? 1 : (Y > 3 ? 2.5 : V + 1)"
  equal(rows("EN", nested, true), (
    (0, "IFy>5ANDNOT(v<2)THEN"), (1, "g=1"), (0, "ELSE"),
    (1, "IFy>3THEN"), (2, "g=2.5"), (1, "ELSE"), (2, "g=v+1"), (1, "ENDIF"), (0, "ENDIF"),
  ))
  equal(rows("NL", nested, false), ((0, "Alsy>5ENNIET(v<2)Dang=1AndersAlsy>3Dang=2,5Andersg=v+1EindAlsEindAls"),))
  equal(rows("EN", "(Y > 5 || V < 2) && T > 1 ? 1 : 2", false), ((0, "IF(y>5ORv<2)ANDt>1THENg=1ELSEg=2ENDIF"),))
}

// Every row is as high as one line; a high symbol makes only its own row
// higher, also where the rule has words.
#context {
  let height(..rules) = measure(textmodel(newmodel("h",
    mvar("T", $t$, 0, "s", 2, "system"), mvar("F_w", $F_"w"$, none, "N", 2, "aux"),
    mvar("Q", $display((d x)/(d t))$, none, "", 2, "aux"), ..rules,
  ))).height
  let plain-row = mrule("F_w", "T")
  let row = height(plain-row, plain-row, plain-row) - height(plain-row, plain-row)
  let one-more(rule) = height(plain-row, plain-row, rule) - height(plain-row, plain-row)
  for rule in (
    mrule("F_w", "T > 5 ? 1 : 2"), mrule("F_w", "(T - 1)^2"), mrule("F_w", "1/2 F_w^2"), mrule("F_w", "T", blank: true),
    mstop("T > 5"), mstop("T > 5 && F_w < 3"), mstop("T > 5", blank: true),
  ) { assert(calc.abs(one-more(rule) - row) < 0.01pt, message: repr(rule) + repr(one-more(rule)) + repr(row)) }
  for rule in (mrule("Q", "T"), mrule("F_w", "Q > 1 && T > 2 ? 1 : 2"), mstop("Q > 1 && T > 2")) {
    assert(one-more(rule) > row + 1pt and one-more(rule) < 2.5 * row, message: repr(rule) + repr(one-more(rule)))
  }
}

= m002: the computation

#equal((ball.T.start, ball.Y.start, ball.V.start), (0.0, 100.0, 0.0))
#equal(ball.steps, 46)
#close(ball.Y.value, 100 - 0.0981 * 45 * 46 / 2)
#close(ball.V.value, -44.145)
#close(mstep(ball, "V", 10), -9.81)
#equal((ball.Y.max, ball.Y.min, ball.T.max), (100.0, -1.5335, 4.5))
// Without a stop condition there is nothing to compute.
#let still = newmodel("still", mvar("K", $k$, "2*3", "N/m", 3, "constant"), mvar("F", $F$, none, "N", 3, "aux"))
#equal((still.steps, still.K.value, still.K.start, still.F.value, still.F.start), (none, 6.0, 6.0, 0.0, none))

= m004: units of an axis

#equal(ball.Y.unitraw, "m")
#diagrammodel(ball, "T", "Y", xcmmax: 5, ycmmax: 3)
#diagrammodel(newmodel("odd", mvar("T", $t$, 0, [weeks], 2, "system"), mvar("N", $N$, 3, "animals", 2, "stock"),
  mrule("N", "N + 1"), mrule("T", "T + 1"), mstop("T >= 4")), "T", "N", xcmmax: 5, ycmmax: 3)

= m006: plain text

#let osc = newmodel("osc",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $Delta t$, 0.01, "s", 2, "system"),
  mvar("M", $m$, 0.5, "kg", 2, "constant"),
  mvar("K", $k$, "2*3", "N/m", 3, "constant"),
  mvar("Fres", $F_"res"$, none, "N", 3, "aux"),
  mvar("A", $a$, none, "m/s^2", 3, "aux"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("X", $x$, 0.1, "m", 3, "stock"),
  mvar("W", $omega$, "sqrt(K/M)", "1/s", 3, "aux"),
  mrule("Fres", "-K * X"),
  mrule("A", "Fres / M"),
  mrule("V", "T < 1 && X > 0 ? V + A * Dt : V", multiline: true),
  mruletext[(damping omitted)],
  mrule("X", "X + V * Dt"),
  mrule("T", "T + Dt", aliasright: $dots.c$),
  mstop("T >= 10"),
)
#same-lines(plaintext(osc, part: "rules"), "F_res := -k*x
a := F_res/m
Als (t < 1) EN (x > 0) Dan
  v := v + a*Δt
Anders
  v := v
EindAls
' (damping omitted)
x := x + v*Δt
t := t + Δt
Als t >= 10 Dan Stop EindAls
")
#same-lines(plaintext(osc, part: "start"), "t := 0          's
Δt := 0,01      's
m := 0,5        'kg
k := 2*3        'N/m
v := 0          'm/s
x := 0,1        'm
ω := Sqrt(k/m)  '1/s
")
#same-lines(plaintext(osc, syntax: "EN"), "' Model rules
F_res := -k*x
a := F_res/m
IF (t < 1) AND (x > 0) THEN
  v := v + a*Δt
ELSE
  v := v
ENDIF
' (damping omitted)
x := x + v*Δt
t := t + Δt
IF t >= 10 THEN STOP ENDIF

' Initial values
t := 0          's
Δt := 0.01      's
m := 0.5        'kg
k := 2*3        'N/m
v := 0          'm/s
x := 0.1        'm
ω := SQRT(k/m)  '1/s
")
#equal(
  ($Delta T$, $lambda$, $t_(1\/2)$, $"Max"$, $F_"w"$, $phi.alt_0$, $v_(x,0)$).map(plain-name),
  ("ΔT", "λ", "[t_1/2]", "[Max]", "F_w", "φ_0", "[v_x,0]"),
)
#equal(
  ("m/s^2", "kg m/s^2", "mol/(L s)", "1/s", "uF", "kWh", "ohm m", "%").map(u => plain-unit(parse-unit(u))),
  ("m/s^2", "kg*m/s^2", "mol/(L*s)", "1/s", "uF", "kWh", "Ohm*m", "%"),
)

= m007: values at a step or a time

#let fall = newmodel("val",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.01, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mrule("V", "V + 9.81 * Dt"),
  mrule("T", "T + Dt"),
  mstop("T >= 3"),
)
#equal((mstep(fall, "V", 100), mstep(fall, "T", 100), mstepat(fall, "V", T: 1), mstepat(fall, "V", T: 2)), (9.81, 1.0, 9.81, 19.62))
#equal(fall.steps, 301)
#equal(mstep(fall, "V", -1), fall.V.value)
#let k = newmodel("k",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.1, "s", 2, "system"),
  mvar("Vy", $v_y$, 10, "m/s", 3, "stock"),
  mvar("E", $E$, none, "J/kg", 3, "aux"),
  mrule("E", "0.5 * Vy^2 + 20"),
  mrule("Vy", "Vy - 9.81 * Dt"),
  mrule("T", "T + Dt"),
  mstop("T >= 3"),
)
#equal((mstepat(k, "T", Vy: 0), mstepat(k, "Vy", T: 1), mstep(k, "E", 0)), (1.1, 0.19, 0.0))
#equal((k.E.min, k.E.max), (20.01805, 190.1828005)) // from step 1
#equal(mcoords(k, "T", "E").len(), k.steps - 1)
#equal(mcoords(k, "T", "Vy").first(), (0.0, 10.0))
#assert(mcoords(fall, "T", "V", points: 20).len() < 30)
// A variable for the second time replaces the first, in its place.
#let twice = newmodel("q", mvar("M", $m$, 1, "kg", 2, "constant"), mvar("N", $n$, 1, "", 2, "constant"), mvar("M", $m$, 2, "kg", 2, "constant"))
#equal((twice.M.start, mvars(twice)), (2.0, ("M", "N")))

= m008: rounded or as typed

#let p = newmodel("p",
  mvar("H", $h$, 3000, "m", 3, "voorraad"),
  mvar("L", $l$, 600, "m", 2, "constante"),
  mvar("R", $r$, 3000, "m", 3, "constante", start-format: "rounded"),
  mvar("S", $s$, 3000, "m", 3, "constante", start-format: "input"),
  mvar("K", $k$, "2*3", "N/m", 3, "constante"),
  mvar("E", $e$, "1.5e-3", "m", 2, "constante"),
  mvar("Z", $z$, "0.50", "m", 1, "constante"),
)
#let start(model, name, ..keys) = text-of(start-content(model.numodel.vars.at(name), current(keys.named())))
#context {
  equal(("H", "L", "S", "K", "E").map(n => start(p, n)), ("3.00 ⋅ 10^3 m", "6.0 ⋅ 10^2 m", "3000 m", "6.00 N m^-1", "1.5 ⋅ 10^-3 m"))
  equal(
    ("H", "L", "R", "K", "Z").map(n => start(p, n, start-format: "input")),
    ("3000 m", "600 m", "3.00 ⋅ 10^3 m", "6.00 N m^-1", "0.50 m"),
  )
  equal(start(p, "Z", syntax: "NL"), "0,5 m")
  equal(start(p, "K", per-mode: "symbol"), "6.00 N/m")
}

= m009: diagrams

#let half = copymodel(fall, "half", Dt: 0.5)
#diagrammodel((half, fall), "T", "V", style: "line", legend: ($Delta t = 0.5$, $Delta t = 0.01$), caption: [Two time steps], xcmmax: 5, ycmmax: 3) <two>
#diagrammodel(fall, "T", "V", figure: false, xcmmax: 5, ycmmax: 3, style: "both", legend: true)
#diagrammodel(k, "T", "Vy", "E", caption: none, xcmmax: 5, ycmmax: 3)
@two
#context equal(query(figure).len(), 4)

= m010 and m018: gaps

#let s = newmodel("s",
  mvar("T", $t$, 0, "s", 2, "systeem"),
  mvar("Dt", $d t$, 0.5, "s", 2, "systeem"),
  mvar("G", $g$, 9.81, "m/s^2", 3, "constante", blank: true),
  mvar("K", $k$, 0.24, "kg/m", 2, "hulp"),
  mvar("H", $h$, 30, "m", 3, "voorraad"),
  mvar("V", $v$, 0, "m/s", 3, "voorraad"),
  mrule("K", "H < 10 ? 3 : 0.24", multiline: true, blank: true),
  mrule("V", "V + (G - K * V^2 / 80) * Dt"),
  mrule("H", "H - V * Dt"),
  mrule("T", "T + Dt"),
  mstop("H <= 0", blank: true),
)
#equal((s.steps, s.H.value < 0), (6, true))
#context {
  let size(..keys) = measure(textmodel(s, ..keys))
  let (open, filled) = (size(), size(blanks: "filled"))
  assert(open.height < filled.height)
  let wide = size(blank-mark: h(5cm))
  assert(wide.width > open.width)
  assert(size(blank-mark: box(height: 2cm)).height > open.height)
  equal(size(blanks: "filled", blank-mark: h(5cm)), filled)
  let stop-row = newmodel("stop-row", mvar("T", $t$, 0, "s", 2, "system"), mstop("T > 1", blank: true))
  let width(mark) = measure(textmodel(stop-row, blank-mark: mark)).width
  assert(width([]) < width($dots.c$) and width($dots.c$) < width(h(5cm)))
}
#same-lines(plaintext(s, part: "rules"), "' k := ...
v := v + (g - k*v^2/80)*dt
h := h - v*dt
t := t + dt
' Als ... Dan Stop EindAls
")
#same-lines(plaintext(s, part: "start"), "t := 0     's
dt := 0,5  's
' g := ...
k := 0,24  'kg/m
h := 30    'm
v := 0     'm/s
")
#same-lines(plaintext(s, part: "rules", blanks: "filled"), "Als h < 10 Dan
  k := 3
Anders
  k := 0,24
EindAls
v := v + (g - k*v^2/80)*dt
h := h - v*dt
t := t + dt
Als h <= 0 Dan Stop EindAls
")

= m011: copies

#let rows(model) = model.numodel.program.map(row => {
  let gap = if row.at("blank", default: false) { "[blank]" }
  (rule: () => row.target + gap + " := " + row.source, text: () => "text", stop: () => "stop " + row.source).at(row.kind)()
})
#let b = newmodel("b",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 1, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("A", $a$, 2, "m/s^2", 3, "aux"),
  mrule("V", "V + A * Dt"),
  mrule("T", "T + Dt"),
  mstop("T >= 4"),
  mrule("A", "2 + 0 * T"), // goes before the stop condition
)
#equal(rows(b), ("V := V + A * Dt", "T := T + Dt", "A := 2 + 0 * T", "stop T >= 4"))
#let b2 = copymodel(b, "b", mruletext(before: "V")[forces], mrule("V", "V + 0", after: "T"))
#equal(rows(b2), ("text", "V := V + A * Dt", "T := T + Dt", "V := V + 0", "A := 2 + 0 * T", "stop T >= 4"))
#let b3 = copymodel(b2, "b", mremoverule("V"), mrule("V", "V + A * Dt", before: "T"), mrule("A", "3", replace: true))
#equal(rows(b3), ("text", "V := V + A * Dt", "T := T + Dt", "A := 3", "stop T >= 4"))
#let b4 = copymodel(b3, "b", mvar("Dt", $d t$, 0.5, "s", 2, "system"), mstop("T >= 2"))
#equal((b4.steps, b4.V.value, mvars(b4)), (5, 5.5, ("T", "Dt", "V", "A")))
#let c = copymodel(b4, "c", Dt: 0.25)
#equal((c.steps, c.V.value, rows(c)), (9, 5.75, rows(b4)))
#let d = copymodel(b4, "d", blank: ("V", "A"), mrule("T", "T + 2 * Dt", replace: true))
#equal(rows(d), ("text", "V[blank] := V + A * Dt", "T := T + 2 * Dt", "A[blank] := 3", "stop T >= 2"))
#equal(rows(b4), ("text", "V := V + A * Dt", "T := T + Dt", "A := 3", "stop T >= 2"))
// Replaced and moved.
#equal(rows(copymodel(b, "e", mrule("A", "5", replace: true, before: "V"))).first(), "A := 5")

= m012: the engine

#let jump = newmodel("p",
  mvar("T", $t$, 0, "s", 2, "system"), mvar("Dt", $d t$, 0.1, "s", 2, "system"), mvar("m", $m$, 80, "kg", 2, "constant"),
  mvar("V", $v$, 0, "m/s", 3, "stock"), mvar("Fz", $F_z$, none, "N", 3, "aux"), mvar("Fw", $F_w$, none, "N", 3, "aux"),
  mvar("N", $n$, 0, "", 2, "aux"),
  mrule("Fz", "m * 9.81"), mrule("Fw", "0.24 * V^2 * 0.5 * 2"), mrule("N", "7 + 0 * T"),
  mrule("V", "V + (Fz - Fw) / m * Dt"), mrule("T", "T + Dt"), mstop("T >= 1"),
)
#equal((jump.steps, jump.N.value), (11, 7.0))
#close(jump.V.value, 9.728417279787808)
#equal(copymodel(jump, "pm", maxiter: 5).steps, 6) // gives a warning
#equal(copymodel(jump, "pr", mrule("N", "randint(6, 6)", replace: true)).N.value, 6.0)
// The same seed gives the same numbers, another seed others.
#let dice(..keys) = copymodel(jump, "dice", mrule("N", "rand()", replace: true), ..keys)
#equal(dice().N.value, dice().N.value)
#assert(dice().N.value != dice(seed: 2).N.value and dice().N.max < 1 and dice().N.min >= 0)

= m013: tables

#let drag = newmodel("d",
  mvar("T", $t$, 0, "s", 3, "system"), mvar("Dt", $Delta t$, 1, "s", 2, "system"), mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("Fw", $F_"w"$, none, "N", 3, "aux"), mvar("A", $a$, none, "m/s^2", 3, "aux"),
  mrule("Fw", "0.24 * V^2"), mrule("A", "(784.8 - Fw) / 80"), mrule("V", "V + A * Dt"), mrule("T", "T + Dt"),
  mstop("T >= 5"),
)
// The cells of a table, without its head.
#let cells(table) = {
  let find(c) = {
    if repr(c.func()) == "table" { return c }
    for x in c.at("children", default: if "child" in c.fields() { (c.child,) } else { () }) {
      let found = find(x)
      if found != none { return found }
    }
  }
  let table = find(table)
  table.children.slice(1).map(cell => text-of(cell.body)).chunks(table.columns.len())
}
#let digits(value, digits) = text-of(shown-value(value, digits, (), sep: "."))
#for (step, v, fw, a) in ((0, 0, 0, 9.81), (1, 9.81, 23.096664, 9.5212917), (2, 19.3312917, 89.6877213097, 8.68890348363)) {
  close(mstep(drag, "V", step), v)
  close(mstep(drag, "Fw", step + 1), fw)
  close(mstep(drag, "A", step + 1), a)
}
#close(mstep(drag, "V", 4), 35.4748011692)
#close(mstep(drag, "Fw", 5), 302.030764319)
#tablemodel(drag, "T", "V", "Fw", "A", steps: "0-2", row: "state", blank: true, given: 1, decimals: (T: 0))
#tablemodel(drag, "T, V, Fw", steps: "0,4-5")
#tablemodel(drag, "T", "Fw", steps: 5, row: "state")

= m014: functions

#let f = newmodel("f",
  mvar("T", $t$, 0, "s", 2, "systeem"), mvar("Dt", $d t$, 0.7, "s", 2, "systeem"), mvar("N", $n$, 1, "", 1, "constante"),
  ..("A", "B", "C", "D", "E").map(name => mvar(name, lower(name), none, "", 3, "hulp")),
  mrule("A", "trunc(-T * 3)"),
  mrule("B", "round(T * 1.37, 2) + round(T) + round(T, N)"),
  mrule("C", "fact(T * 10 / 7)"),
  mrule("D", "logb(T * 1000 + 0.05)"),
  mrule("E", "sin(30 * deg)"),
  mrule("T", "T + Dt"),
  mstop("T >= 3"),
)
#equal((f.A.value, f.B.value, f.C.value, f.D.value, f.E.value), (-8.0, 9.64, 24.0, 3.0, 0.5))
#same-lines(plaintext(f, part: "rules"), "a := Teken(-t*3)*Entier(Abs(-t*3))
b := (Round((t*1,37)*10^2)/10^2) + Round(t) + (Round(t*10^n)/10^n)
c := Fac(t*10/7)
d := Entier(Log(Abs(t*1000 + 0,05)))
e := Sin(30*(Pi/180))
t := t + dt
Als t >= 3 Dan Stop EindAls
")
#let value(expression, ..start) = {
  let vars = start.named().pairs().map(((name, x)) => mvar(name, name, x, "", 3, "constant"))
  newmodel("one", ..vars, mvar("Result", "r", expression, "", 3, "aux")).Result.start
}
#for (expression, expected) in (
  ("2^3^2", 512), ("-2^2", -4), ("2^-1", 0.5), ("1/2pi", 1 / (2 * calc.pi)), ("round(2.346, 2)", 2.35), ("round(1.5) + round(2.5) + round(-0.5)", 4),
  ("floor(-1.5) + ceil(-1.5) + trunc(-1.5)", -4), ("min(3, 1, 2) + max(1, 2)", 3), ("sind(30) + cosd(60) + tand(45)", 2),
  ("asind(1) + acosd(1) + atand(1)", 135), ("atan(1, -1)", 0.75 * calc.pi), ("atand(-1, -1)", -135), ("cot(1) * tan(1)", 1),
  ("sec(1) * cos(1) + csc(1) * sin(1)", 2), ("acot(1) - atan(1)", 0), ("exp(ln(5))", 5), ("sqrt(16) + abs(-2) + sign(-3)", 5),
  ("logb(1234) + logb(0.01)", 1), ("fact(5)", 120), ("180 * deg", calc.pi), ("true + false", 1), ("1 = 1 && !(2 != 2)", 1),
  ("3 > 2 ? 1 < 0 ? 5 : 6 : 7", 6), ("0.1 + 0.2 == 0.3", 1), ("1.5e3 + .5", 1500.5), ("2 · 3 − 1", 5), ("2 ≤ 2", 1), ("2**3", 8),
) { close(value(expression), expected, expression) }
// As the \fp functions of LaTeX: no error, but inf or NaN.
#equal((value("1/0"), value("-1/0"), value("ln(0)")), (float.inf, -float.inf, -float.inf))
#for expression in ("0/0", "sqrt(-1)", "ln(-1)", "asin(2)", "(-8)^(1/3)", "inf - inf") { assert(value(expression).is-nan(), message: expression) }

= m015: meaning of an expression

#let q = newmodel("q",
  mvar("T", $t$, 0, "s", 2, "system"), mvar("Dt", $d t$, 1, "s", 2, "system"), mvar("M", $m$, 4, "kg", 2, "constant"),
  mvar("V", $v$, -3, "m/s", 2, "stock"), mvar("K", $k$, 2, "", 2, "constant"), mvar("E", $E$, "0.5 * M * V^2", "J", 2, "aux"),
  mvar("F", $F$, none, "N", 2, "aux"), mvar("W", $w$, none, "", 2, "aux"), mvar("H", $h$, none, "J", 2, "aux"),
  mrule("F", "sign(V) * K * V^2"), mrule("W", "K/2(K+1)"), mrule("H", "1/2 M V^2"), mrule("T", "T + Dt"), mstop("T >= 2"),
)
#equal((q.E.start, q.steps, q.F.value, q.W.value, q.H.value, q.T.value), (18.0, 3, -18.0, 3.0, 18.0, 2.0))
#context {
  let symbols = (A: $a$, B: $b$, X: $x$)
  let shown(source, words: EN, sep: ".", degrees: false) = {
    let tree = parse(tokenize(source, symbols.keys(), "test"), source, "test")
    text-of(formula(rewrite(tree, degrees), symbols, (words: words, sep: sep))).replace(" ", "")
  }
  for (source, expected) in (
    ("ceil(A + B)", "-INT(-(a+b))"), ("ceil(A * B)", "-INT(-a⋅b)"), ("2 - ceil(A)", "2-(-INT(-a))"),
    ("round(A + 0.123, 2)", "ROUND((a+0.123)⋅10^2)/10^2"), ("round(A * B, 2)", "ROUND(a⋅b⋅10^2)/10^2"),
    ("!(A < B)", "NOT(a<b)"), ("A != B", "a≠b"), ("logb(X)", "INT(LOG10(ABS(x)))"), ("X^(A + 1)", "x^a+1"),
    // A factor in front of the argument, as in m014.
    ("sind(A + B)", "SIN(π/180⋅(a+b))"), ("sind(A * B / 2)", "SIN(π/180⋅a⋅b/2)"), ("sind(A^-2)", "SIN(π/180⋅a^-2)"),
    ("cosd(-A)", "COS(π/180⋅(-a))"), ("cosd(-A * B)", "COS(π/180⋅(-a⋅b))"), ("cosd(-A + B)", "COS(π/180⋅(-a+b))"),
    ("tand((A + B))", "TAN(π/180⋅(a+b))"), ("cotd(A - B)", "1/TAN(π/180⋅(a-b))"), ("sind(ceil(A))", "SIN(π/180⋅(-INT(-a)))"),
    ("sind(A - cosd(B + 1))", "SIN(π/180⋅(a-COS(π/180⋅(b+1))))"), ("sin(A + B)", "SIN(a+b)"), ("asind(A + B)", "180/π⋅ARCSIN(a+b)"),
  ) { equal(shown(source), expected, source) }
  for (source, expected) in (
    ("sind(X)", "SIN(x)"), ("sind(-A)", "SIN(-a)"), ("sin(A + B)", "SIN(180/π⋅(a+b))"), ("cos(-A)", "COS(180/π⋅(-a))"),
    ("sec(A / B)", "1/COS(180/π⋅a/b)"),
  ) { equal(shown(source, degrees: true), expected, source) }
  equal(shown("min(A, 0.5)", words: NL, sep: ","), "Min(a;0,5)")
}

= m016: model files of the LaTeX package

#let body(tex) = tex.split("\n").slice(1).join("\n") // the first line names the writer
#let file(name) = read("models/" + name + ".tex")
#for name in ("ball", "ball-fixed", "kopie", "loop", "pop", "sjab") { same-lines(body(exportmodel(readmodel(file(name)))), body(file(name))) }
#same-lines(body(exportmodel(readmodel(file("ball")), positions: "fixed")), body(file("ball-fixed")))
#same-lines(body(exportmodel(readmodel(file("loop")), positions: "fixed", diagram-style: "edu")), body(file("loop-edu")))
#let sjab = readmodel(file("sjab"))
#equal((sjab.V.start, sjab.steps, sjab.numodel.settings.maxiter), (6.0, 41, 20000))
#equal(readmodel(file("ball"), method: "rk4", maxiter: 90).numodel.settings, (angles: "degrees", maxiter: 90, method: "rk4", seed: 1))
#modelinstructiontext(sjab)
#equal(modelinstructiontext(copymodel(sjab, "copy")), none)
// A model of Typst, written as LaTeX and read back.
#let there = newmodel("model 2",
  mvar("F_w1", $F_"w,l"$, 6.674e-11, "N", 3, "aux", alias: $F ≈ "?"$), mvar("α", $alpha$, 5.972e24, "°", 3, "constant"),
  mvar("Q", "Delta Q", "2 * F_w1", "uJ/(kg K)", 3, "aux", gridx: 2.5, gridy: 1, flowarrow-cloud-tip: false),
  mvar("N", $N$, 3, "animals/d", 3, "stock"), mvar("V", $v_x^2$, 30, [km/h], 3, "constant", decimals: 1),
  mrule("Q", "Q ≥ 2 ? F_w1 · 2pi : 1.5e-3", multiline: true, aliasleft: $(d Q)/(d t)$), mruletext[text & $x$],
  modelinstruction[A *bold* and _slanted_ 50% of $g = 9.81$ in `v_x`.

    Second paragraph.],
)
#same-lines(body(exportmodel(there)), ```tex
\newmodelprefix[angles=radians, engine=lua, maxiter=20000]{modeltwo}
\mprovideunit{\animals}{animals}
\mprovideunit{\kmh}{km/h}
\mvar[alias={F \approx\text{?}}]{Fwone}{F_{\text{w,l}}}{6.674e-11}{\N}{3}{aux}
\mvar{alpha}{\alpha}{5.972e24}{\degree}{3}{constant}
\mvar[gridx=2.5, gridy=1, flowarrow-cloud-tip=false]{Q}{\Delta Q}{2 * \modeltwoFwone}{\uJ\per\kg\per\K}{3}{aux}
\mvar{N}{N}{3}{\animals\per\day}{3}{stock}
\mvar[decimals=1]{V}{v_x^2}{30}{\kmh}{3}{constant}
\mrule*[aliasleft={\frac{dQ}{dt}}]{Q}{\modeltwoQ >= 2 ? \modeltwoFwone * 2pi : 1.5e-3}
\mruletext{\text{text \&}\ x}
\begin{modelinstruction}
A \textbf{bold} and \emph{slanted} 50\% of $g = 9.81$ in \texttt{v\_x}.

Second paragraph.
\end{modelinstruction}
```.text)
#let back = readmodel(exportmodel(there))
#equal(back.numodel.vars.pairs().map(((_, v)) => (v.symbol, v.value, v.type)), there.numodel.vars.pairs().map(((_, v)) => (v.symbol, v.value, v.type)))
#for (source, expected) in (
  ("F_{\\text{res}}", $F_"res"$), ("\\Delta t", $Delta t$), ("v_x^2", $v_x^2$), ("\\tfrac12", $1/2$), ("\\varphi", $phi$),
  ("\\vec F", $arrow(F)$), ("x''", $x''$), ("\\sin x + \\frac{a}{b}", $sin x + a/b$), ("9{,}81", $9 class("normal", comma) 81$),
  ("v \\text{ if $x > 0$}", $v" if "x > 0$),
) { equal(math-content(source), expected, source) }
// Text with accents, spaces after commands, lists and quantities.
#for (source, expected) in (
  ("co\\\"ordinaat, \\'e\\'en, na\\\"\\i ef, gar\\c con, \\c{c}, \\ss{} \\oe uvre", "coördinaat, één, naïef, garçon, ç, ß œuvre"),
  ("5\\,\\degree C, 20\\%\\ldots so\\ldots\\ so", "5\u{2009}°C, 20%…so… so"), ("a\\_b \\{c\\}", "a_b {c}"),
) { equal(plain(tokens-of(source)), expected, source) }
#let of(source) = text-content(tokens-of(source))
#equal(of("Now \\emph{very} \\textbf{big}."), [Now #emph[very] #strong[big].])
#equal(of("First.\n\nSecond\nline."), [First.

  Second line.])
#equal(of("\\begin{itemize}\\item a \\item b\\end{itemize}").children.map(item => item.body), ([a ], [b]))
#context assert(measure(of("$h = \\qty{600}{\\m}$")).width > measure(of("$h = 600$")).width)

= m017: decimals

#let n = newmodel("p",
  mvar("H", $h$, 3000, "m", 3, "stock", decimals: 2), mvar("G", $g$, 9.81, "m/s^2", 3, "constant", decimals: 0),
  mvar("S", $s$, 0.000123, "m", 2, "constant", decimals: 6), mvar("Z", $z$, 0.000123, "m", 2, "constant", decimals: 2),
  mvar("B", $b$, 12345678, "m", 2, "constant", decimals: 0), mvar("F", $f$, 0.000123, "m", 2, "constant"),
  mvar("I", $i$, 3000, "m", 3, "constant", decimals: 1, start-format: "input"), mvar("K", $k$, "2*3", "m", 3, "constant", decimals: 2),
)
#context {
  equal(
    mvars(n).map(name => start(n, name)),
    ("3000.00 m", "10 m s^-2", "0.000 123 m", "0.00 m", "12 345 678 m", "1.2 ⋅ 10^-4 m", "3000 m", "6.00 m"),
  )
  let pre(name) = { let v = n.numodel.vars.at(name); text-of(prefixed-content(v.value, v.digits, v.atoms, current((:)))) }
  equal((pre("H"), pre("F")), ("3.00 km", "120 μm"))
  for (x, unit, expected) in (
    (0.00025, "m^3", "250 cm^3"), (0.025, "m^3", "25 dm^3"), (25, "m^3", "25 m^3"), (2.5e-5, "m^2", "25 mm^2"), (2.5e6, "m^2", "2.5 km^2"),
    (0.05, "cm^3", "50 mm^3"), (0.005, "1/m", "5.0 km^-1"), (5e4, "kg", "50 Mg"), (5e-4, "kg", "500 mg"), (5e4, "m/s", "50 km s^-1"),
    (0.05, "kg/m^3", "50 g m^-3"), (999.6, "m", "1.0 km"), (0, "m", "0 m"), (-1500, "W", "-1.5 kW"),
    // Where siunitx has no prefix, or one that nobody uses.
    (3000, "m^2", "3.0 ⋅ 10^3 m^2"), (0.05, "cm", "500 μm"), (5000, "cm", "50 m"), (5e4, "°C", "5.0 ⋅ 10^4 °C"), (5e4, "h", "5.0 ⋅ 10^4 h"),
    (5e4, "", "5.0 ⋅ 10^4"),
  ) { equal(text-of(prefixed-content(x, 2, parse-unit(unit), current((:)))), expected, x, unit) }
}

= m019: Runge-Kutta

#let e = newmodel("e",
  mvar("T", $t$, 0, "s", 3, "system"), mvar("Dt", $Delta t$, 0.5, "s", 2, "system"), mvar("K", $k$, 0.24, "kg/m", 2, "constant"),
  mvar("V", $v$, 0, "m/s", 4, "stock"), mvar("Y", $y$, 0, "m", 4, "stock"), mvar("Fw", $F_w$, none, "N", 4, "aux"),
  mvar("A", $a$, none, "m/s^2", 4, "aux"),
  mrule("Fw", "K * V^2"), mrule("A", "9.81 - Fw / 80"), mrule("V", "V + A * Dt"), mrule("Y", "Y + V * Dt"), mrule("T", "T + Dt"),
  mstop("T >= 5"),
)
#let r = copymodel(e, "r", method: "rk4")
#equal((r.steps, e.steps), (11, 11))
#close(r.Y.value, 110.00541392)
#close(e.Y.value, 121.956931076)
#close(r.A.min, 5.07015520283)
#equal(r.A.max, 9.81)
#for (step, v, fw, a) in ((0, 0, 0, 9.81), (1, 4.89300356598, 5.7459561352, 9.73817554831), (2, 9.71487884133, 22.6509290164, 9.52686338729)) {
  close(mstep(r, "V", step), v)
  close(mstep(r, "Fw", step), fw)
  close(mstep(r, "A", step), a)
}
#textmodel(r)

= The cases of the Lua tests: flows, places, arrows and RK4

#let data = json("cases.json")
#for case in data.layout {
  let vars = (:)
  for (name, v) in case.vars {
    let (type, ..at) = v.split(" ")
    let (x, y) = if at == () { (none, none) } else { at.first().split(",").map(x => if x != "" { float(x) }) }
    vars.insert(name, (type: type, x: x, y: y, step: name in case.step))
  }
  let rules = case.rules.map(((target, source)) => (target, tokenize(source, vars.keys(), "test")))
  let flows = classify(vars, rules)
  let layout = arrange(vars, flows, style: case.style, columns: case.columns)
  let flows = layout.flows
  let needs = (:)
  for (target, tokens) in rules {
    let used = tokens.filter(tk => tk.t == "var").map(tk => tk.s)
    needs.insert(target, vars.keys().filter(name => name != target and name in used))
  }
  for (key, map) in case.flows {
    let got = flows.at(key).pairs().map(((a, b)) => (a, if type(b) == array { b.join(",", default: "") } else { b })).to-dict()
    equal(got.pairs().sorted(), map.pairs().sorted(), key, case.rules)
  }
  for (name, at) in case.spots { equal(layout.spots.at(name).map(float), at.map(float), name, case.style, case.rules) }
  let arrows = causal-arrows(vars, flows, needs, layout.spots, style: case.style)
  equal(arrows.map(a => a.from + " > " + a.to + " " + a.bend), case.arrows, case.style, case.rules)
}
#for case in data.rk4 {
  let names = case.vars.keys()
  let rules = case.rules.map(((target, source)) => (target, parse(tokenize(source, names, "test"), source, "test")))
  let (system, problems, notes) = analyse(case.vars, rules)
  equal(problems, case.problems, case.rules)
  equal(notes, case.notes, case.rules)
  let got = if system != none { (system.time, system.dt, system.stocks.map(array.first), system.aux.map(array.first)) }
  equal(got, case.system, case.rules)
}

= The graphic model

#for style in ("tight", "forrester", "edu") { graphicmodel(s, diagram-style: style, graphscalex: 1.6, graphscaley: 1.4) }
#context {
  let size(..keys) = measure(graphicmodel(ball, ..keys))
  assert(size(graphscalex: 3).width > size().width)
  assert(size(gridmaxx: 2).height > size().height)
}

= Settings

#numodelsetup(syntax: "NL", blanks: "filled", xcmmax: 6)
#context equal((current((:)).words.at("if"), current((:)).sep, current((:)).blanks, current((syntax: "EN")).words.at("if")), ("Als", ",", "filled", "IF"))
#numodelsetup(syntax: "EN")[#context equal((current((:)).words.at("if"), current((:)).blanks), ("IF", "filled"))]
#context equal(current((:)).words.at("if"), "Als")
#numodelsetup(syntax: ("if": "SI", then: "ALORS"), decimal-separator: "comma")
#context equal((current((:)).words.at("if"), current((:)).words.at("else"), current((:)).sep), ("SI", "ELSE", ","))

All tests passed.
