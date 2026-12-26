// The text model in English and in CoachTaal, with a decimal point and a
// decimal comma, as it was typed, and with words of one's own.
//
//   typst compile --root ../.. languages.typ

#import "../lib.typ": *

#set text(font: "New Computer Modern")

#let ball = newmodel("ball",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.05, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("Y", $y$, 100, "m", 3, "stock"),
  mvar("G", $g$, -9.81, "m/s^2", 3, "constant"),
  mrule("V", "Y < 50 ? V : V + G * Dt"),
  mrule("Y", "Y + V * Dt"),
  mrule("T", "T + Dt"),
  mstop("Y <= 2"),
)

= 1. The language of the text, here English
#textmodel(ball)

= 2. `syntax: "NL"`
#textmodel(ball, syntax: "NL")

= 3. The same with a decimal point
#textmodel(ball, syntax: "NL", decimal-separator: "point")

= 4. `syntax: "FPEVAL"`, the rules as typed
#textmodel(ball, syntax: "FPEVAL")

= 5. A Dutch text has CoachTaal and commas by itself
#[
  #set text(lang: "nl")
  #textmodel(ball)
  #diagrammodel(ball, "T", "Y", ycmmax: 4)
]

= 6. Words of one's own
#textmodel(ball, decimal-separator: "comma", syntax: (
  "if": "SI", then: "ALORS", "else": "SINON", endif: "FINSI", stop: "STOP",
  model: "modèle", start: "valeurs initiales",
))
