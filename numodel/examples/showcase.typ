// A lift with a counterweight: a conditional rule over several rows,
// gaps shown as dots, a graphic model with at most six columns, and
// everything in CoachTaal, since the text is Dutch.
//
//   typst compile --root ../.. showcase.typ

#import "../lib.typ": *

#set page("a4", margin: 1cm)
#set text(font: "New Computer Modern", lang: "nl")

#let lift = newmodel("lift",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.03, "s", 1, "system"),
  mvar("Tend", $T$, 5.6, "s", 2, "system"),

  mvar("J", $j$, 1.1, "m/s^3", 2, "constant"),
  mvar("G", $g$, 9.81, "m/s^2", 3, "constant"),
  mvar("Mcab", $m_"cab"$, 700, "kg", 3, "constant"),
  mvar("Mcon", $m_"con"$, 400, "kg", 3, "constant"),
  mvar("Frol", $F_"rol"$, 40, "N", 2, "constant"),

  mvar("FzCab", $F_"z,cab"$, none, "N", 3, "aux"),
  mvar("FzCon", $F_"z,con"$, none, "N", 3, "aux"),
  mvar("FzNet", $F_"z,net"$, none, "N", 3, "aux"),
  mvar("Fmotor", $F_"motor"$, none, "N", 3, "aux"),

  mvar("EZ", $E_"z"$, none, "J", 3, "stock"),
  mvar("Esys", $E_"sys"$, none, "J", 3, "stock"),
  mvar("Pout", $P_"out"$, none, "W", 3, "aux"),
  mvar("Pz", $P_"z"$, none, "W", 3, "aux"),

  mvar("A", $a$, 0, "m/s^2", 2, "stock"),
  mvar("V", $v$, 0, "m/s", 1, "stock"),
  mvar("H", $h$, 0, "m", 1, "stock"),

  mrule("FzCab", "Mcab * G"),
  mrule("FzCon", "Mcon * G"),
  mrule("FzNet", "FzCab - FzCon"),
  mrule("A", "(T < Tend / 4) || (T > Tend * 3 / 4) ? A + J * Dt : A - J * Dt", multiline: true),
  mrule("V", "V + A * Dt"),
  mrule("H", "H + V * Dt", aliasright: $dots.c$),
  mrule("Fmotor", "(Mcab + Mcon) * A + FzNet + Frol", aliasright: $dots.c$),
  mrule("Pz", "(Mcab - Mcon) * G * V"),
  mrule("Pout", "Frol * V"),
  mrule("EZ", "EZ - Pz * Dt"),
  mrule("Esys", "Esys - Pout * Dt + Pz * Dt"),
  mrule("T", "T + Dt"),
  mstop("T >= Tend"),
)

= Tekstmodel
#textmodel(lift)

= Grafisch model
#align(center, graphicmodel(lift, gridmaxx: 6))

= Diagram
#diagrammodel(lift, "T", "H", ycmmax: 8)
