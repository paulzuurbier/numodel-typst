// One model, n(t) = r t, in the three styles of the graphic model and
// with other arrows and valves.
//   tight      the valve has the name of its variable
//   forrester  the usual drawing in system dynamics: r stands apart, with
//              an arrow to a valve without a name
//   edu        both
//
//   typst compile --root ../.. diagram-styles.typ

#import "../lib.typ": *

#set text(font: "New Computer Modern")

#let fill = newmodel("fill",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 1, "s", 2, "system"),
  mvar("N", $n$, 0, "", 1, "stock"),
  mvar("R", $r$, 5, "1/s", 2, "constant"),
  mrule("N", "N + R * Dt"),
  mrule("T", "T + Dt"),
  mstop("T >= 5"),
)
#let show-as(..settings) = {
  let keys = settings.named().pairs().map(((key, value)) => key + ": " + repr(value)).join(", ", default: "(without settings)")
  (graphicmodel(fill, ..settings), raw(keys, lang: "typc"))
}

= The styles
#grid(columns: 2, gutter: 1.5em, align: (center, left + horizon),
  ..show-as(diagram-style: "tight"),
  ..show-as(diagram-style: "forrester"),
  ..show-as(diagram-style: "edu"),
  ..show-as(), // tight is the default
)

= Arrows, valves and clouds
#grid(columns: 2, gutter: 1.5em, align: (center, left + horizon),
  ..show-as(flowarrow-cloud-tip: true),
  ..show-as(flowarrow-style: "hollow"),
  ..show-as(valve-style: "circle", flowarrow-cloud-tip: true),
  ..show-as(diagram-style: "forrester", flowarrow-cloud-tip: false),
  ..show-as(diagram-style: "forrester", flowarrow-style: "filled", valve-style: "circle"),
)
