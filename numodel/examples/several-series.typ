// Diagrams with several curves: variables of one model, one variable of
// several models, and both.  The axes fit all curves.
//
//   typst compile --root ../.. several-series.typ

#import "../lib.typ": *

#set text(font: "New Computer Modern")
// The curves fill the whole diagram, so the legend goes next to it.
#numodelsetup(legend-pos: "outer north east", ycmmax: 8)

#let osc = newmodel("a",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.01, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 3, "aux"),
  mvar("X", $x$, 0.10, "m", 3, "stock"),
  mvar("Y", $y$, 0.05, "m", 3, "stock"),
  mvar("M", $m$, 0.250, "kg", 3, "constant"),
  mvar("K", $k$, 40, "N/m", 2, "constant"),
  mrule("V", "V - (K / M) * X * Dt"),
  mrule("X", "X + V * Dt"),
  mrule("Y", "Y + 0.5 * V * Dt"),
  mrule("T", "T + Dt"),
  mstop("T >= 1.5"),
)
// The same oscillator with a stiffer spring.
#let stiff = copymodel(osc, "b", K: 80)

= One curve
#diagrammodel(osc, "T", "X")

= Two variables with the same unit
#diagrammodel(osc, "T", "X", "Y")

= Two models
#diagrammodel((osc, stiff), "T", "X", style: "line", legend: ($k = #osc.K.qty$, $k = #stiff.K.qty$))

= Two models, two variables
#diagrammodel((osc, stiff), "T", "X", "Y")
