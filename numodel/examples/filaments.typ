// Two filaments that heat up: the flows of a stock are found in rules
// such as T + (P - s T^4) dt / C, also between parentheses.
//
//   typst compile --root ../.. filaments.typ

#import "../lib.typ": *

#set text(font: "New Computer Modern")

#let ptc = newmodel("ptc",
  mvar("T", $t$, 0, "s", 4, "system"),
  mvar("Dt", $d t$, 1e-4, "s", 1, "system"),
  mvar("Ub", $U_"b"$, 18, "V", 2, "constant"),
  mvar("Rnul", $R_0$, "5.0", "ohm", 2, "constant"),
  mvar("Tnul", $T_0$, 293, "K", 3, "constant"),
  mvar("Wtc", $alpha$, "5.2e-3", "1/K", 2, "constant"),
  mvar("SB", $epsilon sigma A$, 7.14e-14, "", 3, "constant"),
  mvar("Mc", $m c$, 3e-5, "J/K", 1, "constant"),
  mvar("I", $I$, 0, "A", 4, "aux"),
  mvar("Rpar", $R_(1,2)$, "5.0", "ohm", 2, "aux"),
  mvar("Rser", $R_3$, "5.0", "ohm", 2, "aux"),
  mvar("Upar", $U_(1,2)$, 0, "V", 3, "aux"),
  mvar("User", $U_3$, 0, "V", 3, "aux"),
  mvar("Ppar", $P_(1,2)$, 0, "W", 3, "aux"),
  mvar("Pser", $P_3$, 0, "W", 3, "aux"),
  mvar("Tpar", $T_(1,2)$, 293, "K", 1, "stock"),
  mvar("Tser", $T_3$, 293, "K", 1, "stock"),
  mrule("I", "Ub / (Rser + Rpar / 2)"),
  mrule("Upar", "I * Rpar / 2"),
  mrule("User", "I * Rser"),
  mrule("Ppar", "I^2 * Rpar / 4"),
  mrule("Pser", "I^2 * Rser"),
  mrule("Tpar", "Tpar + (Ppar - SB * Tpar^4) * Dt / Mc"),
  mrule("Tser", "Tser + (Pser - SB * Tser^4) * Dt / Mc"),
  mrule("Rpar", "Rnul * (1 + Wtc * (Tpar - Tnul))"),
  mrule("Rser", "Rnul * (1 + Wtc * (Tser - Tnul))"),
  mrule("T", "T + Dt"),
  mstop("T >= 0.3"),
)

= Text model
#textmodel(ptc)

= Graphic model
#align(center, graphicmodel(ptc))

= Temperatures
#diagrammodel(ptc, "T", "Tpar", "Tser", style: "line")
