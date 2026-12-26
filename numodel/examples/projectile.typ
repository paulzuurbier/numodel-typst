// A projectile, launched at 30 m/s under an angle of 60 degrees: two
// movements in one model, and a diagram of the path, with the same scale
// on both axes.
//
//   typst compile --root ../.. projectile.typ

#import "../lib.typ": *

#set text(font: "New Computer Modern")

#let proj = newmodel("proj",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.02, "s", 2, "system"),
  mvar("Vx", $v_x$, "30 * cosd(60)", "m/s", 3, "stock"),
  mvar("X", $x$, 0, "m", 3, "stock"),
  mvar("G", $g$, -9.81, "m/s^2", 3, "constant"),
  mvar("Vy", $v_y$, "30 * sind(60)", "m/s", 3, "stock"),
  mvar("Y", $y$, 0, "m", 3, "stock"),
  mrule("Vy", "Vy + G * Dt"),
  mrule("X", "X + Vx * Dt"),
  mrule("Y", "Y + Vy * Dt"),
  mrule("T", "T + Dt"),
  mstop("Y < 0"),
)

= Text model
#textmodel(proj)

= Graphic model
#align(center, graphicmodel(proj))

= Path
#diagrammodel(proj, "X", "Y", equal: true, xcmmax: 12)
