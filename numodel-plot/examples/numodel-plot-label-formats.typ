// The five axis-label formats:
//   ieee       v (m/s)        (default)
//   iso        v / (m/s)      ISO 80000-1
//   brackets   v [m/s]        older physics convention
//   qty-only   v
//   unit-only  m/s
//
//   typst compile --root .. numodel-plot-label-formats.typ

#import "../lib.typ": *

#for format in ("ieee", "iso", "brackets", "qty-only", "unit-only") {
  block(breakable: false)[
    *axis-label-format: "#format"*

    #drawplot(
      xmin: 0, xmax: 10, ymin: 0, ymax: 20,
      xlabelqty: $t$, xlabelunit: "s", ylabelqty: $v$, ylabelunit: "m/s",
      axis-label-format: format,
      addplot(x => 2 * x),
    )
  ]
}
