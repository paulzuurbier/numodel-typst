// A ball dropped from 100 m: a stock for the height and one for the
// velocity, shown as text, as a graphic model and as a diagram.
//
//   typst compile --root ../.. free-fall.typ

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

= Text model
#textmodel(ball)

= Graphic model
#align(center, graphicmodel(ball))

= Diagram
#diagrammodel(ball, "T", "Y", ycmmax: 8)

After #mqty(ball.T, ball.T.value) the ball is at #mqty(ball.Y, ball.Y.value), with a speed of
#mqty(ball.V, calc.abs(ball.V.value)).
