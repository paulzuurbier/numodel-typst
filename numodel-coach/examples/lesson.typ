// A lesson with a model that opens in Coach 7.  The Coach file is an
// attachment of the pdf:
//   typst compile --root . numodel-coach/examples/lesson.typ
// lesson-files.typ writes it next to the pdf instead.

#import "../../numodel/lib.typ": *
#import "../lib.typ": *

#set page(width: 16cm, height: auto, margin: 1.5cm)
#set text(lang: "nl")

#let ball = newmodel("bal",
  mvar("T", $t$, 0, "s", 3, "system"),
  mvar("Dt", $d t$, "0.05", "s", 2, "system"),
  mvar("Y", $y$, 100, "m", 3, "stock"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("Fz", $F_"z"$, none, "N", 3, "aux"),
  mvar("Fw", $F_"w"$, none, "N", 3, "aux"),
  mvar("Fres", $F_"res"$, none, "N", 3, "aux"),
  mvar("A", $a$, none, "m/s^2", 3, "aux"),
  mvar("M", $m$, "0.50", "kg", 2, "constant"),
  mvar("G", $g$, 9.81, "m/s^2", 3, "constant"),
  mvar("K", $k$, 0.015, "kg/m", 2, "constant"),
  mrule("Fz", "M * G"),
  mrule("Fw", "K * V^2", blank: true),
  mrule("Fres", "Fz - Fw"),
  mrule("A", "Fres / M"),
  mrule("V", "V + A * Dt"),
  mrule("Y", "Y - V * Dt"),
  mrule("T", "T + Dt"),
  mstop("Y <= 0"),
  modelinstruction[
    Een bal van $"0,50" "kg"$ valt vanaf $100 "m"$ hoogte. Voor de luchtweerstand geldt $F_"w" = k v^2$.

    + Vul de ontbrekende modelregel in.
    + Bepaal de *eindsnelheid* $v_"eind"$.
    + Leg uit waarom dan $F_"w" = F_"z"$.
  ],
)

= Vallen met luchtweerstand

#modelinstructiontext(ball)

#textmodel(ball)

De bijlagen van deze pdf openen in Coach 7: het tekstmodel en het grafische model.

#coachmodel(ball, "vallen")
#coachmodel(ball, "vallen-grafisch", mode: "graphic")
