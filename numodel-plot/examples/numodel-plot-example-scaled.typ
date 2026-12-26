// Automatic powers of ten.  The energy runs to 5e7 J and the time to
// 1e5 s; the axis labels become "E (MJ)" and "t (ks)" and the tick
// numbers stay small.
//
//   typst compile --root .. numodel-plot-example-scaled.typ

#import "../lib.typ": *

#drawplot(
  xmin: 0, xmax: 100000,
  ymin: 0, ymax: 50000000,
  xlabelqty: $t$, xlabelunit: "s",
  ylabelqty: $E$, ylabelunit: "J",
  {
    addplot(x => 500 * x)
    addlegendentry[$E = P thin t$ met $P = qtyPlain("500", "W")$]
  },
)
