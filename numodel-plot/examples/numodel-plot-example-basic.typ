// Minimal example: v = 2t on a clean tick lattice, with axis labels built
// from a quantity and a unit (default IEEE format: "v (m/s)").
//
//   typst compile --root .. numodel-plot-example-basic.typ

#import "../lib.typ": *

#drawplot(
  xmin: 0, xmax: 10,
  ymin: 0, ymax: 20,
  xlabelqty: $t$, xlabelunit: "s",
  ylabelqty: $v$, ylabelunit: "m/s",
  {
    addplot(x => 2 * x)
    addlegendentry($v = 2 thin t$)
  },
)
