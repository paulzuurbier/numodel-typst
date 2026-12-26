// Manual of numodel for Typst.  From the folder of the bundle:
//   typst compile --root . numodel/numodel-manual.typ

#import "lib.typ"
#import "lib.typ": *
#import "src/display.typ": formula, rewrite
#import "src/expr.typ": parse, tokenize
#import "src/setup.typ": current

#let version = toml("../typst.toml").package.version

#set document(title: "The numodel package for Typst", author: "Paul Zuurbier")
#set page("a4", margin: (x: 2.3cm, y: 2.2cm), numbering: "1")
#set text(font: "New Computer Modern", size: 10pt, lang: "en")
#set par(justify: true)
#set heading(numbering: "1.1")
#show heading: set block(above: 1.6em, below: 0.9em)
#show raw: set text(font: "DejaVu Sans Mono", size: 8pt)
#show link: set text(fill: rgb("#0050a0"))
#show ref: set text(fill: rgb("#0050a0"))
#set table(stroke: none, inset: (x: 5pt, y: 3.5pt), align: left + horizon)

// The halos take the colour of the example frames.
#show: match-backgrounds

#let frame(body) = block(
  width: 100%, breakable: false, inset: 9pt, radius: 2pt, fill: luma(97%), stroke: 0.4pt + luma(50%), body,
)
// Code with its own result.  The settings of an example stay inside it;
// `with` holds the models that it uses.
#let example(code, columns: 1, with: (:)) = {
  let result = numodelsetup(xcmmax: 8, ycmmax: 5)[#eval(code.text, mode: "markup", scope: dictionary(lib) + with)]
  frame(if columns == 2 {
    grid(columns: (1fr, auto), column-gutter: 1em, align: (top, horizon), code, result)
  } else {
    code
    v(0.4em)
    align(center, result)
  })
}
// The model in the code #let name = newmodel(...).
#let made(code, with: (:)) = {
  let source = code.text.slice(code.text.position("newmodel("))
  eval(source, mode: "code", scope: dictionary(lib) + with)
}
#let rules(..cells, head: true) = {
  set par(justify: false)
  show table.cell.where(y: 0): it => if head { strong(it) } else { it }
  block(breakable: false, table(table.hline(stroke: 0.6pt), ..cells, table.hline(stroke: 0.6pt)))
}
#let line = table.hline(stroke: 0.3pt)

#align(center)[
  #text(17pt)[The #text(font: "DejaVu Sans Mono", 15pt)[numodel] package for Typst]

  Paul Zuurbier #h(1em) version #version
]

#v(0.5em)
#block(inset: (x: 1.5cm))[
  Numerical models for physics teaching.  You write a model once: its variables, its rules and
  when it stops.  The document shows it as a text model and as a graphic model, computes it, and
  makes diagrams and tables of the results, so that all of them always agree.  This is the Typst
  version of the LaTeX package of the same name; models go from one to the other as files.
]

#v(1em)
#layout(size => {
  let contents = outline(depth: 1, title: none)
  // Two columns, of which the first gets the odd line.
  let height = measure(width: (size.width - 2em.to-absolute()) / 2, contents).height
  block(height: height / 2 + 0.7em, columns(2, gutter: 2em, contents))
})

= First example

A ball falls from a height of 100 m.

#let ball-code = ```typ
#import "numodel-bundle/numodel/lib.typ": *

#let ball = newmodel("ball",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.1, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 2, "stock"),
  mvar("Y", $y$, 100, "m", 3, "stock"),
  mvar("G", $g$, -9.81, "m/s^2", 3, "constant"),
  mrule("V", "V + G * Dt"),
  mrule("Y", "Y + V * Dt"),
  mrule("T", "T + Dt"),
  mstop("Y <= 0"),
)
```
#let ball = made(ball-code)
#frame(ball-code)

Three commands show it: as text, as a drawing, and as a diagram of what it computes.

#example(columns: 2, with: (ball: ball), ```typ
#textmodel(ball)
```)
#example(columns: 2, with: (ball: ball), ```typ
#graphicmodel(ball)
```)
#example(columns: 2, with: (ball: ball), ```typ
#diagrammodel(ball, "T", "Y")
```)

The results can be used in the text.  In this manual a model stays available after the example
that defines it.

#example(with: (ball: ball), ```typ
The ball lands after #mqty(ball.T, ball.T.value) with a speed of
#mqty(ball.V, calc.abs(ball.V.value)), and passes 50 m after
#mqty(ball.T, mstepat(ball, "T", Y: 50)).
```)

The package consists of two folders, `numodel` and `numodel-plot`, that stay next to each other;
everything of numodel-plot is available too.  The computation is fast: a model with five rules
and 20,000 steps, with a diagram, takes about a second.

= A model

`newmodel(name, ...)` takes a name, for messages and legends, and the declarations below, in the
order of the text model.  Settings of one model go between them: `method`, `maxiter`, `angles` and
`seed` (@settings).  A name of a variable is a word of letters, digits and underscores, such as
`V`, `F_w` or `x1`; it is used in the rules, while the symbol is what the reader sees.

== Variables: `mvar`

#frame(```typ
mvar(name, symbol, start value, unit, significant figures, type, ..options)
```)

/ Symbol: maths, `$F_"res"$`, or a string that is read as maths.
/ Start value: a number, or `none` for a variable that a rule computes.  A string is computed and may
  use the variables before it: `"0.5 * M * V^2"`.  A number can be a string as well, to keep its zeros
  with `start-format: "input"`: `"0.50"`.
/ Unit: as in numodel-plot: `"m/s^2"`, `"J/(kg K)"`, `"kWh"`, `"uF"`, or with the names of siunitx,
  #raw("`\\m\\per\\s`").  An unknown word, `"animals"`, is printed as it is; `""` is no unit.
/ Significant figures: used wherever a value of this variable is printed.  With the option
  `decimals: 2` it gets two decimals instead, never with a power of ten.
/ Type: one of these, or its name in CoachTaal.

#rules(
  columns: (auto, auto, 1fr),
  [type], [CoachTaal], [],
  line,
  [`"stock"`], [`"voorraad"`], [builds up in time; its rule refers to its own value.  A rectangle in the graphic model.],
  [`"aux"`], [`"hulp"`], [an auxiliary, computed from other variables.  A circle.],
  [`"constant"`], [`"constante"`], [a circle with two dashes],
  [`"system"`], [`"systeem"`], [the time, the time step, the end time; not in the graphic model],
)

Options: `decimals`, `start-format` and `blank` (@settings, @blanks), `gridx` and `gridy` for a place in
the graphic model (@placing), `flowarrow-cloud-tip` for the flows of one stock, and `alias`, `aliasleft`
and `aliasright` for another text in the table (@blanks).

== Rules: `mrule`, `mruletext` and `mstop`

`mrule("V", "V + G * Dt")` gives a variable a new value.  Write the expression as in a program, with
the names of the variables and a decimal point.  For two cases there is `condition ? this : that`;
with `multiline: true` the table shows it on several rows.

#let chute-code = ```typ
#let chute = newmodel("chute",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $Delta t$, 0.05, "s", 2, "system"),
  mvar("M", $m$, 80, "kg", 2, "constant"),
  mvar("K", $k$, none, "kg/m", 2, "aux"),
  mvar("A", $a$, none, "m/s^2", 3, "aux"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("H", $h$, 800, "m", 3, "stock"),
  mruletext[_forces_],
  mrule("K", "H < 600 ? 14 : 0.24", multiline: true),
  mrule("A", "(M * 9.81 - K * V^2) / M"),
  mruletext[_movement_],
  mrule("V", "V + A * Dt"),
  mrule("H", "H - V * Dt"),
  mrule("T", "T + Dt"),
  mstop("H <= 0"),
)
```
#let chute = made(chute-code)
#frame(chute-code)
#example(with: (chute: chute), ```typ
#textmodel(chute)
```)

`mruletext` adds a row of text.  `mstop` is the condition that ends the computation; a model without it
is shown but not computed.  The rules are carried out from top to bottom, so their order matters.
Every operator and function is in @expressions.

= The text model

`textmodel(model)` gives the table.  It breaks across pages and then repeats its head;
`breakable: false` keeps it together.  A rule that is too long for its column continues on the next line, a little to
the right.  Every setting of @settings can be given for one table, and
`table: (inset: 4pt)` passes arguments to Typst's own `table`.

The language of the table follows the language of the text: with `#set text(lang: "nl")` it is
CoachTaal with decimal commas, otherwise English.  `syntax` chooses one, or brings your own words.

#example(with: (ball: ball), ```typ
#textmodel(ball, syntax: "NL")
#textmodel(ball, syntax: "FPEVAL", units: false)
#textmodel(ball, decimal-separator: "comma", syntax: (
  "if": "SI", then: "ALORS", "else": "SINON", endif: "FINSI", stop: "STOP",
  model: "modèle", start: "valeurs initiales",
))
```)

`"FPEVAL"` shows the rules as you typed them.  In a dictionary, words that you leave out are English;
the names of the functions can be changed as well: `sqrt: "RACINE"`.

*Start values* are rounded to the significant figures of the variable, with a power of ten where that
is needed.  `start-format: "input"` prints them as they were typed:

#example(```typ
#let s = newmodel("s",
  mvar("H", $h$, 3000, "m", 3, "stock"),
  mvar("K", $k$, "0.240", "kg/m", 2, "constant"),
)
#s.H.qty and #s.K.qty #h(2em)
#numodelsetup(start-format: "input")[#s.H.qty and #s.K.qty]
```)

= The graphic model

`graphicmodel(model)` draws the stocks and flows.  You do not describe the drawing: the rules
determine what is in it, and the order of the variables where it stands.  The drawing is a box in the
line; use `align(center, ...)` or `figure(...)` to place it.

== Three styles

The model `fill` has one rule, `mrule("N", "N + R * Dt")`, in which $n$ is a stock and $r$ a constant.

#let fill = newmodel("fill",
  mvar("Dt", $d t$, 1, "s", 2, "system"),
  mvar("N", $n$, 0, "", 1, "stock"),
  mvar("R", $r$, 5, "1/s", 2, "constant"),
  mrule("N", "N + R * Dt"),
)
#example(with: (fill: fill), ```typ
#graphicmodel(fill, diagram-style: "tight") #h(1cm)
#graphicmodel(fill, diagram-style: "forrester") #h(1cm)
#graphicmodel(fill, diagram-style: "edu")
```)

/ `"tight"`: the default; the valve carries the name of the variable that sets the flow, which is not
  drawn anywhere else.
/ `"forrester"`: the usual drawing in system dynamics: the valve has no name, the variable stands
  apart with an arrow to the valve, and a cloud marks the edge of the model.
/ `"edu"`: both: a valve with a name, and the variable apart with an arrow.

The parts can be chosen separately: `flowarrow-style: "filled"` or `"hollow"`, `valve-style: "edu"` (a
circle with a name), `"circle"` or `"valve"` (the bow tie), and `flowarrow-cloud-tip: true` or `false`.
`graphscalex` and `graphscaley` are the distances between the columns and the rows, in centimetres.
The shapes themselves follow the size of the text: `#text(8pt, graphicmodel(ball))` makes them smaller.
A long name is printed smaller to stay inside its shape.

== How the flows are found <flows>

Flows are read from the rules of the stocks.  A rule is split at every `+` and `-` into terms.  The
stock itself is left out; every other term is an inflow with a plus and an outflow with a minus.  A
difference between parentheses is split too: `(A - B) * Dt` is an inflow and an outflow, while
`(A + B) * Dt` and `sin(A - B) * Dt` are one flow.  System variables, such as the time step, do not count.

- A formula is not a name.  To name a flow, give it a variable of its own: `mrule("Q", "K * A")`.
- A stock has one inflow valve on its left and one outflow valve on its right.  A second inflow comes in
  from above; a second outflow goes up there when no inflow does.  Beside the stock is a flow to or from
  another stock, or else the last named flow.  A second flow between stocks runs over the row in an arch.
  Any other flows are left out.
  Write `(A + B) * Dt` for one valve with an arrow from each, or add an auxiliary for the total.
- When one variable fills several stocks, or drains them, its valve is drawn once, with a curved
  arrow for every extra stock.
- Every other variable in a rule gives an arrow to the variable that the rule computes, except the
  system variables.

#let flow(..parts) = graphicmodel(
  newmodel("f", mvar("Dt", $d t$, 1, "", 2, "system"), ..parts), graphscalex: 1.55, graphscaley: 1.2,
)
#let stock(name) = mvar(name, name, 0, "", 2, "stock")
#let aux(name) = mvar(name, name, 1, "", 2, "aux")
#let constant(name) = mvar(name, name, 1, "", 2, "constant")
#rules(
  columns: (auto, 1fr, auto),
  [term], [result in the style `"tight"`], [],
  line,
  [`+ F * Dt`], [one variable, not a stock: a valve with the name $F$], flow(stock("S"), aux("F"), mrule("S", "S + F * Dt")),
  [`- F * Dt`], [the same, as an outflow], flow(stock("S"), aux("F"), mrule("S", "S - F * Dt")),
  [`+ 0.5 * Dt`], [no variable: a valve without a name], flow(stock("S"), mrule("S", "S + 0.5 * Dt")),
  [`+ G * S * Dt`], [several variables: a valve without a name and an arrow from each, here also from the stock itself], flow(stock("S"), constant("G"), mrule("S", "S + G * S * Dt")),
  [`+ V * Dt`], [a stock: a valve without a name and an arrow from that stock], flow(stock("V"), stock("S"), mrule("S", "S + V * Dt")),
  [`- F * Dt` in the rule of $A$, \ `+ F * Dt` in that of $B$], [the same term in two rules: a flow between the stocks], flow(stock("A"), stock("B"), aux("F"), mrule("A", "A - F * Dt"), mrule("B", "B + F * Dt")),
  [`- K * A * Dt` in the rule of $A$, \ `+ K * A * Dt` in that of $B$], [the same with several variables: no name, and an arrow from each], flow(stock("A"), stock("B"), constant("K"), mrule("A", "A - K * A * Dt"), mrule("B", "B + K * A * Dt")),
  [`+ F * Dt + G * Dt` in the rule of $B$, \ `- F * Dt` in that of $A$], [a second inflow: it comes in from above], flow(stock("B"), stock("A"), aux("F"), aux("G"), mrule("A", "A - F * Dt"), mrule("B", "B + F * Dt + G * Dt")),
)

== Where everything goes <placing>

The parts stand in columns and rows, counted from 0 at the lower left.  Stocks and valves are on row 0,
auxiliaries on row 1 and constants on row 2, each row from left to right in the order of the
variables.  Stocks with a flow between them stay together, in the direction of the flow.  With fewer
auxiliaries than constants, the auxiliaries are centred under the constants; a row of stocks that is
narrower than the constants ends under the last constant; and without auxiliaries the constants
stand on row 1.

So you steer the drawing with the order of the variables, which does not change what the model
computes.  Here $F_"res"$ comes between the two forces that it is computed from, and one constant has a
fixed place, above the force that needs it:

#example(columns: 2, ```typ
#let drag = newmodel("drag",
  mvar("Dt", $Delta t$, 0.01, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("S", $s$, 0, "m", 3, "stock"),
  mvar("A", $a$, none, "m/s^2", 3, "aux"),
  mvar("Fz", $F_"z"$, none, "N", 3, "aux"),
  mvar("Fres", $F_"res"$, none, "N", 3, "aux"),
  mvar("Fw", $F_"w"$, none, "N", 3, "aux"),
  mvar("M", $m$, 0.5, "kg", 2, "constant"),
  mvar("K", $k$, 0.02, "kg/m", 2, "constant",
    gridx: 2, gridy: 2),
  mrule("Fz", "M * 9.81"),
  mrule("Fw", "K * V^2"),
  mrule("Fres", "Fz - Fw"),
  mrule("A", "Fres / M"),
  mrule("V", "V + A * Dt"),
  mrule("S", "S + V * Dt"),
)
#graphicmodel(drag, graphscalex: 1.8)
```)

- A fixed place is a number of columns and rows; `gridx: 1.5` stands between two columns, and negative
  numbers are allowed.  With only `gridx` the variable stays on the row of its type.  The other parts
  avoid it; a second flow of a stock is left out when something with a fixed place stands above that stock.
- `gridmaxx: 6` allows at most six columns.  What does not fit starts a new row, and what came before
  moves up.
- A flow back to an earlier stock, as between two tanks that exchange water, goes over the top; its
  valve is on row 1.
- Arrows are straight.  They bend around a shape that is exactly in the way, and from a stock to a valve on the same row.
- In the styles `"forrester"` and `"edu"` the variable of a valve has a place on its own row, so there
  its order counts too.

#example(columns: 2, ```typ
#let tanks = newmodel("tanks",
  mvar("Dt", $d t$, 1, "s", 2, "system"),
  mvar("A", $A$, 9, "L", 2, "stock"),
  mvar("B", $B$, 0, "L", 2, "stock"),
  mvar("P", $P$, none, "L/s", 2, "aux"),
  mvar("Q", $Q$, none, "L/s", 2, "aux"),
  mvar("K", $k$, 0.1, "1/s", 2, "constant"),
  mrule("P", "K * A"),
  mrule("Q", "K * B"),
  mrule("A", "A - P * Dt + Q * Dt"),
  mrule("B", "B + P * Dt - Q * Dt"),
)
#graphicmodel(tanks)
```)

= Computed values <values>

A model with `mstop` is computed when it is defined.  Before every step all values are recorded and
the stop condition is checked; then the rules are carried out in order.  Step 0 therefore holds the
start values, and step $n$ what the rules have made after $n$ rounds.

An auxiliary that is computed from the stocks belongs to the state _before_ its round: the force
in step 5 is the force for the velocity in step 4.  In step 0 it has no value yet, unless you give it a
start value, such as `"0.5 * M * V^2"`.  RK4 (@rk4) does not have this shift.

== In the text

#rules(
  head: false,
  columns: (auto, 1fr),
  [`ball.V.value`, `ball.V.start`], [the last value and the start value, numbers to compute with],
  [`ball.V.min`, `ball.V.max`], [the lowest and the highest value],
  [`mstep(ball, "V", 10)`], [the value in step 10; step −1 is the last one],
  [`mstepat(ball, "V", T: 2)`], [the value in the first step where $t$ reaches 2; other variables can be used as well: `mstepat(ball, "T", Y: 50)` is the time at which $y$ comes down to 50],
  [`ball.steps`], [the number of steps, with step 0],
  line,
  [`mnum(ball.V, x)`], [a number $x$, rounded like $v$],
  [`mqty(ball.V, x)`, `mpre(ball.V, x)`], [the same with the unit; `mpre` with a prefix, 1.5 km for 1500 m],
  [`ball.V.num`, `.qty`, `.pre`], [the start value, printed in these three ways],
  [`ball.V.text`, `ball.V.unit`], [the symbol and the unit],
  [`ball.V.unitraw`, `.type`, `.digits`], [as given in `mvar`],
  [`mvars(ball)`], [the names of all variables],
)

#example(with: (ball: ball), ```typ
After #mqty(ball.T, 1) the speed is #mqty(ball.V, calc.abs(mstepat(ball, "V", T: 1))). \
#for name in mvars(ball) [#ball.at(name).text in #ball.at(name).unit#h(1em)]
```)

== Diagrams: `diagrammodel`

`diagrammodel(model, x, y)` is a figure with one variable against another.  The axes, with their
units, are those of numodel-plot, and so are the millimetre dots.  More names give more curves, if they have the
same unit:

#let energy-code = ```typ
#let nrg = newmodel("nrg",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.1, "s", 2, "system"),
  mvar("M", $m$, 0.5, "kg", 3, "constant"),
  mvar("G", $g$, 9.81, "m/s^2", 3, "constant"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("Y", $y$, 100, "m", 3, "stock"),
  mvar("Ep", $E_"p"$, "M * G * Y", "J", 3, "aux"),
  mvar("Ek", $E_"k"$, "0.5 * M * V^2", "J", 3, "aux"),
  mrule("V", "V - G * Dt"),
  mrule("Y", "Y + V * Dt"),
  mrule("Ep", "M * G * Y"),
  mrule("Ek", "0.5 * M * V^2"),
  mrule("T", "T + Dt"),
  mstop("Y <= 0"),
)
```
#let nrg = made(energy-code)
#frame(energy-code)
#example(columns: 2, with: (nrg: nrg), ```typ
#diagrammodel(
  nrg, "T", "Ep", "Ek",
  caption: [Energy of the ball],
  legend-pos: "outer north east",
) <energy>
In @energy the sum is constant.
```)

Several models in one diagram, here with another time step (@copies), and a curve of your own:

#example(with: (ball: ball), ```typ
#let rough = copymodel(ball, "rough", Dt: 1)
#diagrammodel(
  (ball, rough), "T", "Y",
  style: "both", legend: ($d t = 0.1 "s"$, $d t = 1 "s"$), legend-pos: "outer north east",
  addplot(t => 100 - 4.905 * t * t, stroke: 0.4pt + red, legend: [exact]),
)
```)

#rules(
  columns: (auto, auto, 1fr),
  [argument], [default], [meaning],
  line,
  [`style`], [`"marks"`], [the computed points; `"line"` a line through them, `"both"` both],
  [`legend`], [`auto`], [with several curves; or `true`, `false`, or the texts],
  [`caption`], [`auto`], [_y(t)-diagram_; or your own, or `none`],
  [`figure`], [`true`], [`false` gives the diagram without a figure],
  [`placement`], [`none`], [of the figure: `auto`, `top` or `bottom` lets it float],
  [`points`], [`auto`], [about how many points to draw per curve, `0` for all.  From the setting `plot-points`, 1000.  Points that lie very close to the one before are left out.],
  [`plot`, `series`], [], [arguments for every `addplot`, `plot: (mark: "x")`, and for each one, `series: ((color: red), (:))`],
)

Every other argument goes to numodel-plot: `xcmmax` and `ycmmax` for the size, `equal: true` for a path
such as $y$ against $x$, `legend-pos`, `grid`, and so on.  Elements such as `addplot` and `addnode` go
between the names and the settings, as above.  For a diagram that is built from the ground,
#box[`mcoords(ball, "T", "V")`] gives the points for `addplot`.

== Tables: `tablemodel`

#example(with: (nrg: nrg), ```typ
#tablemodel(nrg, "T", "V", "Y", "Ek", steps: "0-3, 45") #v(1mm)
#tablemodel(nrg, "T", "V", "Y", "Ek", steps: "0-3",
  blank: true, given: 1, table: (inset: 5pt))
```)

`steps` is `"0-5"` if you leave it out.  `blank: true` leaves the cells empty, except the first column and
the first `given` rows; the answer version fills them in (@blanks).  `row: "state"` puts the
auxiliaries next to the stocks that they were computed from, as a student does by hand.  `decimals: (T: 1)`
and `digits: (V: 2)` print a column differently from how the variable is declared.

= Exercises <blanks>

`blank: true` with `mvar`, `mrule` or `mstop` marks what the student has to fill in.  The setting
`blanks: "filled"` turns the exercise into its answers.  The model always computes with the full rules,
so diagrams and values are the same in both.

#let gap-code = ```typ
#let gap = newmodel("gap",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.5, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 2, "stock"),
  mvar("G", $g$, 9.81, "m/s^2", 3, "constant", blank: true),
  mrule("V", "V + G * Dt", blank: true),
  mrule("T", "T + Dt"),
  mstop("T >= 3", blank: true),
)
```
#let gap = made(gap-code)
#frame(gap-code)
#example(with: (gap: gap), ```typ
#textmodel(gap)
#textmodel(gap, blank-mark: box(width: 3cm, repeat[.]))
#textmodel(gap, blanks: "filled")
```)

One line at the top of a document switches everything, tables of values too:

#frame(```typ
#numodelsetup(blanks: if "answers" in sys.inputs { "filled" } else { "open" })
// typst compile --input answers=yes worksheet.typ
```)

*Other texts.*  `alias` replaces a whole cell or row, `aliasleft` and `aliasright` the part before or after
the equals sign: `mvar("Y", $y$, 50, "m", 3, "stock", aliasright: $dots.c$)`.  These stay in the answer
version as well.

= Copies with changes <copies>

`copymodel(model, name, ...)` makes a new model from another.  A variable with a value gets another start
value; declarations are added or replace what was there; the original stays as it is.

#frame(```typ
#let half = copymodel(ball, "half", Dt: 0.05)              // another time step
#let task = copymodel(ball, "task", blank: ("V", "Y"))     // gaps for these rules
#let wrong = copymodel(chute, "wrong",                     // one other rule
  mrule("H", "H + V * Dt", replace: true))
#let drag = copymodel(ball, "drag",                        // more variables and rules
  mvar("K", $k$, 0.003, "1/m", 2, "constant"),
  mvar("A", $a$, none, "m/s^2", 3, "aux"),
  mrule("A", "G + K * V^2", before: "V"),
  mrule("V", "V + A * Dt", replace: true))
#let exact = copymodel(ball, "exact", method: "rk4")       // settings of the model
```)

- `mvar` with a name that exists replaces that variable in its place.
- `mrule` adds a rule, before the stop condition or where `before: "V"` or `after: "V"` puts it: at the
  rule for that variable.  `mruletext` takes the same two arguments.
- `replace: true` replaces the one rule for that variable, and `mremoverule("V")` removes its rules.
- `mstop` replaces the stop condition.

The same changes work inside `newmodel`, since declarations are ordinary values.  They can come from a
variable or a loop too: `newmodel("x", ..shared, mrule(...))` with `#let shared = (mvar(...), mvar(...))`.

= Runge--Kutta <rk4>

By default the rules are carried out literally, one after the other: the method of Euler, as in Coach.
It is slightly wrong as soon as a rate changes.  With `method: "rk4"` the model is computed with the
classical fourth-order method of Runge and Kutta, which is far more precise for the same time step.  The rules
stay the same; the text model shows them as differential equations.  Here is a fall with drag of 5 s, over a
distance of 110.005 m:

#let fall-code = ```typ
#let euler = newmodel("euler",
  mvar("T", $t$, 0, "s", 2, "system", decimals: 1),
  mvar("Dt", $Delta t$, 0.5, "s", 2, "system"),
  mvar("K", $k$, 0.0030, "1/m", 2, "constant"),
  mvar("V", $v$, 0, "m/s", 4, "stock"),
  mvar("Y", $y$, 0, "m", 6, "stock"),
  mvar("A", $a$, none, "m/s^2", 3, "aux"),
  mrule("A", "9.81 - K * V^2"),
  mrule("V", "V + A * Dt"),
  mrule("Y", "Y + V * Dt"),
  mrule("T", "T + Dt"),
  mstop("T >= 5"),
)
```
#let euler = made(fall-code)
#frame(fall-code)
#example(with: (euler: euler), ```typ
#let rk4 = copymodel(euler, "rk4", method: "rk4")
#textmodel(rk4)
The distance is #mqty(euler.Y, euler.Y.value) with Euler
and #mqty(rk4.Y, rk4.Y.value) with RK4.
```)

In each step the stocks change at the same time, so the order of the rules does not matter, and
the auxiliaries in a step belong to the stocks in that step.

RK4 solves differential equations, so the model has to be one.  There is a rule `T + Dt` for the time,
and the time step is a variable without a rule.  Every rule of a stock is the stock plus or minus terms with the
time step as a factor, once; a condition may choose between such forms.  All other variables are
computed without the time step and without needing themselves.  When a model does not fit, the message names every
rule and the reason.  The usual ones:

#rules(
  columns: (auto, 1fr, 1fr),
  [rule], [why not], [instead],
  line,
  [`T + 0.1`], [the time step has no name], [a variable `Dt` of 0.1],
  [`Dv` := `A * Dt`, `V + Dv`], [a change per step is not a rate], [`V + A * Dt`],
  [`X + V * Dt + 0.5 * A * Dt^2`], [the time step must be a factor once], [`X + V * Dt`; RK4 accounts for the change of $v$ itself],
  [`N * (1 - K * Dt)`], [not the stock plus a rate times the time step], [`N - K * N * Dt`],
  [`Y < 0 ? -V : V + A * Dt`], [a jump], [Euler, or a force that acts below $y = 0$],
  [`F` from `A` and `A` from `F`], [a circle; with Euler one of them is from the step before], [solve the equations on paper, or Euler],
  [`rand()`], [a rate has one value for one state], [Euler],
)

Use RK4 when the outcome counts: drag, orbits, oscillations, a fit to measurements.  It gives no advantage in a
step where something switches, such as a parachute that opens, and it does not repair a time step that is too large:
halve it to check that the outcome hardly changes.

= Model files, LaTeX and Coach <files>

== Reading: `readmodel`

#frame(```typ
#let ball = readmodel(read("ball.tex"))
#let big = readmodel(read("worksheet.tex"), "big", method: "rk4")
```)

This reads a file that was written by `\exportmodel` of the LaTeX package, a model that was saved by the
web app #link("https://modelleren.toetswikkels.nl/")[Modelleren], and also a LaTeX document with models in it, as long as it
declares them with plain `\mvar`, `\mrule`, `\mstop`, `\copymodel` and so on.  With several models in the
file, give the name.  The result is a model like any other.  Settings at the end replace those in the file.

A file can hold an instruction for the student.  `modelinstructiontext(ball)` prints it.  In Typst it is
written as `modelinstruction[...]` between the other declarations.  Of the LaTeX in such a text these are
understood: formulas, quantities, bold and italic, accents and lists; other commands give a warning.

== Writing: `exportmodel`

`exportmodel(ball)` is the text of a model file, for `\input` in a LaTeX document or for the web app; @saving shows how to
save it.

A name in LaTeX has letters only, so `F_w` becomes `Fw` and `x1` becomes `xone`.  `name: "task"` gives the model another
name, and `positions: "fixed"` writes the place of every variable in the graphic model, so that it cannot
change later.

== Saving files <saving>

Typst can put files in the PDF that it makes, as attachments.  That works for a model file and for a table for
a spreadsheet:

#frame(```typ
#pdf.attach("/ball.tex", bytes(exportmodel(ball)))

#let rows = mcoords(ball, "T", "V").map(p => p.map(str).join(";"))
#let csv = ("t;v", ..rows).join("\n").replace("\u{2212}", "-").replace(".", ",")
#pdf.attach("/ball.csv", bytes(csv))
```)

The slash keeps the name of a folder out of the name of the attachment.  `str` writes a real minus sign, which a spreadsheet does not read
as a number; the first `replace` makes it a hyphen, the second gives decimal commas.  Not every PDF reader shows
attachments: Adobe Acrobat, Firefox and Okular do, many readers on a phone do not.

From Typst 0.15 on a document can also consist of several files, a _bundle_:

#frame(```typ
#document("lesson.pdf")[#include "lesson.typ"]
#asset("models/ball.tex", exportmodel(ball))
```)
#frame(```sh
typst compile --features bundle --format bundle files.typ folder
```)

This part of Typst is still experimental and is not in its web app.  `asset` stands beside the documents, not in
one.  In every version a file can be read from the document with a command, one at a time:

#frame(```typ
#metadata(exportmodel(ball)) <ball>
```)
#frame(```sh
typst query document.typ "<ball>" --field value --one | jq -j . > ball.tex
# In PowerShell:
typst query document.typ "<ball>" --field value --one |
  ConvertFrom-Json | Set-Content -NoNewline ball.tex
```)

== A file for Coach 7

The separate module `numodel-coach` in the bundle makes a file of a model that opens in Coach 7, as a text model or
as a graphical model.  It has a manual of its own.

== Plain text: `plaintext`

The rules and start values to paste into Coach, as a string; `raw` shows it with a fixed width:

#example(columns: 2, with: (chute: chute), ```typ
#raw(plaintext(chute), block: true)
```)

The language is CoachTaal, or English with `syntax: "EN"`.  `part: "rules"` or `"start"` gives one half
without a heading.  Gaps become remarks, unless you ask for `blanks: "filled"`.  Letters stay letters, $Delta t$
is Δt, and a symbol with a comma or a space goes between brackets.  Names of functions and units follow Coach.
Coach computes a text model with the method of Euler, also when `method` is `"rk4"` here.

= Settings <settings>

#frame(```typ
#numodelsetup(syntax: "NL", units: false)          // from here on
#numodelsetup(blanks: "filled")[ ... ]             // only in this content
#textmodel(ball, units: false)                     // only for this one
```)

#rules(
  columns: (auto, auto, 1fr),
  [key], [default], [meaning],
  line,
  [`syntax`], [`auto`], [`"EN"`, `"NL"`, `"FPEVAL"` or a dictionary with words; `auto` follows the language of the text],
  [`decimal-separator`], [`auto`], [`"comma"` or `"point"`; `auto` follows the syntax],
  [`units`], [`true`], [start values in the text model with their units],
  [`start-format`], [`"rounded"`], [or `"input"`, as typed],
  [`blanks`], [`"open"`], [gaps for the student, or `"filled"`],
  [`blank-mark`], [`auto`], [what a gap shows; `auto` is $dots.c$],
  [`table-style`], [`(:)`], [arguments of `table` for every text model and table of values],
  line,
  [`diagram-style`], [`"tight"`], [`"forrester"` or `"edu"`],
  [`flowarrow-style`], [`auto`], [`"filled"` or `"hollow"`; `auto`, here and below, follows the style],
  [`valve-style`], [`auto`], [`"edu"`, `"circle"` or `"valve"`],
  [`flowarrow-cloud-tip`], [`auto`], [a cloud at the open end of a flow: `true` or `false`],
  [`graphscalex`, `graphscaley`], [`2`], [width of a column and height of a row in cm],
  [`gridmaxx`], [`0`], [most columns, `0` for no limit],
  [`plot-points`], [`1000`], [about how many points a curve gets, `0` for all],
)

`numodelsetup` takes the settings of numodel-plot too, such as `per-mode: "symbol"` for m/s instead of
m s#super[−1], `xcmmax` and `grid`.  The following belong to one model, and go into `newmodel` or `copymodel`:

#rules(
  columns: (auto, auto, 1fr),
  [key], [default], [meaning],
  line,
  [`method`], [`"euler"`], [or `"rk4"`, see @rk4],
  [`maxiter`], [`20000`], [the computation stops after this many steps, with a warning],
  [`angles`], [`"radians"`], [the unit of angles in the program that the text model is written for.  With `"degrees"` the text model shows `sind(x)` as SIN(x).  What is computed stays the same: `sin` takes radians and `sind` degrees.],
  [`seed`], [`1`], [another number gives other random numbers],
)

*Warnings.*  Typst has no warnings for packages.  numodel therefore asks for a font that does not exist, so its
warnings look like this, in lower case:

#frame(```
warning: unknown font family: numodel: model ball stopped after 20000 steps, the safety limit maxiter. ...
```)

= Expressions <expressions>

The first column is what you type in a rule, the others what `textmodel` makes of it in English and
in CoachTaal.  Angles are in radians here; with `angles: "degrees"` the factor moves to the other functions.

#let shown(source, syntax) = context {
  let cfg = current((syntax: syntax))
  let names = (x: $x$, y: $y$, a: $a$, b: $b$, n: $n$)
  let tree = parse(tokenize(source, names.keys(), "manual"), source, "manual")
  math.equation(formula(rewrite(tree, false), names, cfg))
}
#let conditional(syntax) = context {
  let w = current((syntax: syntax)).words
  [#w.at("if") $x$ #w.then ... #w.at("else") ... #w.endif]
}
#{
  set par(justify: false)
  show table.cell.where(y: 0): strong
  let row(..sources) = for s in sources.pos() { (raw(s), shown(s, "EN"), shown(s, "NL")) }
  // As a header, so that it is never the last line of a page.
  let part(title) = (table.header(
    level: 2, repeat: false, table.cell(colspan: 3, inset: (top: 7pt, bottom: 3.5pt), emph(title)), table.hline(stroke: 0.3pt),
  ),)
  table(
    columns: (4.4cm, 1fr, 1fr),
    table.header(table.hline(stroke: 0.6pt), [rule], [English], [CoachTaal], table.hline(stroke: 0.6pt)),
    ..part[Computing],
    ..row("x + y - a", "x * y / a", "x^2", "2 pi x"),
    ..part[Comparing],
    ..row("x < y", "x <= y", "x = y", "x != y", "x > 0 && y > 0", "x > 0 || y > 0", "!(x < y)"),
    [`x ? a : b`], conditional("EN"), conditional("NL"),
    ..part[Functions],
    ..row("abs(x)", "sign(x)", "sqrt(x)", "exp(x)", "ln(x)", "min(x, y)", "max(x, y)", "fact(n)"),
    ..row("floor(x)", "ceil(x)", "trunc(x)", "round(x)", "round(x, 2)", "logb(x)"),
    ..part[Angles in radians, and in degrees],
    ..row("sin(x)", "cos(x)", "tan(x)", "asin(x)", "acos(x)", "atan(x)", "sind(x)", "cosd(x)", "tand(x)", "asind(x)", "acosd(x)", "atand(x)"),
    ..row("cot(x)", "sec(x)", "csc(x)", "acot(x)", "asec(x)", "acsc(x)"),
    ..part[Constants and random numbers],
    ..row("pi", "deg", "true", "false", "inf", "rand()", "randint(1, 6)"),
    table.hline(stroke: 0.6pt),
  )
}

- `cot`, `sec`, `csc` and their inverses exist in degrees as well: `cotd`, `acotd` and so on.  `atan(y, x)`, `atand(y, x)`,
  `acot(x, y)` and `acotd(x, y)` give the angle of a point in the right quadrant.
- `round` rounds a half to the even digit, `round(x, 2)` to two decimals; `floor`, `ceil` and `trunc` take a number of
  decimals too.  `logb(x)` is the power of ten of $x$.
- Conditions are numbers: 1 for true, 0 for false.  `==` is the same as `=`, `**` the same as `^`, and the signs of a printed formula
  work as well: `·`, `≤`, `≥`, `≠`, `−`.
- The sign for multiplying may be left out: `2pi`, `1/2 M V^2` is $1/2 m v^2$.  Between letters a space is needed.
- Two values count as equal when they differ by less than a billionth, so $t >= 1$ is reached by ten steps of 0.1.
- As in LaTeX, a wrong computation gives no message but `inf` or `nan`: `1/0`, `sqrt(-1)`.

= Coming from LaTeX

#rules(
  columns: (auto, 1fr),
  [LaTeX], [Typst],
  line,
  ```tex \newmodelprefix{ball}```, ```typ #let ball = newmodel("ball", ...)```,
  ```tex \mvar{V}{v}{0}{\m\per\s}{3}{stock}```, ```typc mvar("V", $v$, 0, "m/s", 3, "stock")```,
  ```tex \mvar[decimals=2, gridx=1]...```, ```typc mvar(..., decimals: 2, gridx: 1)```,
  ```tex \mrule{V}{\ballV + \ballG * \ballDt}```, ```typc mrule("V", "V + G * Dt")```,
  ```tex \mrule*{K}{\ballH < 6 ? 14 : 0.24}```, ```typc mrule("K", "H < 6 ? 14 : 0.24", multiline: true)```,
  ```tex \mstop{\ballY <= 0}```, ```typc mstop("Y <= 0")```,
  ```tex \computemodel```, [not needed],
  ```tex \switchmodelprefix{ball} \textmodel```, ```typc textmodel(ball)```,
  ```tex \graphicmodel[diagram-style=edu]```, ```typc graphicmodel(ball, diagram-style: "edu")```,
  ```tex \diagrammodel[prefix={a,b}]{T}{V}{label}```, ```typ #diagrammodel((a, b), "T", "V") <label>```,
  ```tex \tablemodel[steps=0-4]{T,V}```, ```typc tablemodel(ball, "T", "V", steps: "0-4")```,
  ```tex \tablemodel[num={T={...}}]...```, ```typc tablemodel(..., decimals: (T: 0), digits: (V: 2))```,
  ```tex \ballVmax, \ballV, \ballVqty```, ```typc ball.V.max, ball.V.value, ball.V.qty```,
  ```tex \qty{\mstepat{V}{T}{2}}{\m\per\s}```, ```typc mqty(ball.V, mstepat(ball, "V", T: 2))```,
  ```tex \mcoords{T}{V}```, ```typc mcoords(ball, "T", "V")```,
  ```tex \copymodel[Dt=0.05]{ball}{half}```, ```typc copymodel(ball, "half", Dt: 0.05)```,
  ```tex \mrule[replace]{V}{...}```, ```typc mrule("V", "...", replace: true)```,
  ```tex \numodelsetup{syntax=NL}```, ```typc numodelsetup(syntax: "NL")```,
  ```tex \input{ball.tex}```, ```typ #let ball = readmodel(read("ball.tex"))```,
  ```tex \NumodelForEachVar{...}```, ```typc for name in mvars(ball) { ... }```,
)

Models give the same results, the same text model and the same graphic model, with these exceptions:

- names inside the shapes are a little larger, and a long name shrinks instead of running over the edge;
- a diagram of several models has no point in step 0 for a variable that has no value there;
- the text model shows `pi`, `true` and `inf` as #sym.pi, 1 and #sym.infinity;
- `mpre` writes 5000 cm as 50 m and not as 5.0 dam, and gives °C and hours no prefix;
- in plain text a condition within a condition is written out as a second IF;
- there is one way of computing, in binary numbers of 15 to 16 digits, so there is no `engine`;
- a file for Coach 7 is an attachment of the PDF or an asset of a bundle, see the manual of numodel-coach.

= Requirements

Typst 0.14.2 or later; tested with 0.14.2 and 0.15.1.  No other packages.  To use the package in any
document without its path, copy the folder of the bundle to `typst/packages/local/numodel/`#raw(version) in the data folder
of your system (`%APPDATA%` on Windows, `~/.local/share` on Linux, `~/Library/Application Support` on macOS), and write

#frame(raw("#import \"@local/numodel:" + version + "\": *", lang: "typ"))
