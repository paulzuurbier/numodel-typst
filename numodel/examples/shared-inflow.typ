// One flow that fills two stocks: the valve is drawn once, with a second
// arrow in a curve below the first stock.
//
//   typst compile --root ../.. shared-inflow.typ

#import "../lib.typ": *

#set text(font: "New Computer Modern")

#let share = newmodel("share",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.1, "s", 1, "system"),
  mvar("R", $r$, 5, "m^3/s", 2, "aux"),
  mvar("Va", $V_1$, 0, "m^3", 3, "stock"),
  mvar("Vb", $V_2$, 0, "m^3", 3, "stock"),
  mrule("R", "5"),
  mrule("Va", "Va + R * Dt"),
  mrule("Vb", "Vb + R * Dt"),
  mrule("T", "T + Dt"),
  mstop("T >= 5"),
)

= Text model
#textmodel(share)

= Graphic model
#align(center, graphicmodel(share))
