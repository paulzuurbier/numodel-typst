// An undamped oscillator, m x'' + k x = 0.  The velocity is an auxiliary
// that uses its own previous value.
//
//   typst compile --root ../.. oscillator.typ

#import "../lib.typ": *

#set text(font: "New Computer Modern")

#let osc = newmodel("osc",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.01, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 3, "aux"),
  mvar("X", $x$, 0.10, "m", 3, "stock"),
  mvar("M", $m$, 0.250, "kg", 3, "constant"),
  mvar("K", $k$, 40, "N/m", 2, "constant"),
  mrule("V", "V - (K / M) * X * Dt"),
  mrule("X", "X + V * Dt"),
  mrule("T", "T + Dt"),
  mstop("T >= 1.5"),
)

= Text model
#textmodel(osc)

= Graphic model
#align(center, graphicmodel(osc))

= Displacement
#diagrammodel(osc, "T", "X")
