// Units: printed with the start values or left out, for one table or for
// all, and in three forms.
//
//   typst compile --root ../.. units.typ

#import "../lib.typ": *

#set text(font: "New Computer Modern")

#let ball = newmodel("ball",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.05, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("Y", $y$, 100, "m", 3, "stock"),
  mvar("G", $g$, -9.81, "m/s^2", 3, "constant"),
  mrule("V", "V + G * Dt"),
  mrule("Y", "Y + V * Dt"),
  mrule("T", "T + Dt"),
  mstop("Y <= 2"),
)

= With units, the default
#textmodel(ball)

= One table without: `textmodel(ball, units: false)`
#textmodel(ball, units: false)

= From here on: `numodelsetup(per-mode: "symbol")`
#numodelsetup(per-mode: "symbol")
#textmodel(ball)

= A value in the text
#table(columns: 4, stroke: none, column-gutter: 1em,
  table.header[as typed][`num`][`qty`][`pre`],
  ..for x in (3000, "0.0125", "2.5e6") {
    let m = newmodel("m", mvar("S", $s$, x, "m", 2, "constant"))
    (raw(str(x)), m.S.num, m.S.qty, m.S.pre)
  },
)
