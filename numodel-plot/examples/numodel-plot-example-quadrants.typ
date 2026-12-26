// Axis placement across all nine quadrant combinations: 4 with a single
// quadrant, 4 with a half-plane, and 1 with all four.  An axis through
// the middle has its label 2em past its end instead of beside the tick
// labels, and a halo around its tick labels.
//
//   typst compile --root .. numodel-plot-example-quadrants.typ

#import "../lib.typ": *

#set page("a4", margin: 1cm)
#set text(size: 10pt)

// Compact plots so 9 fit on a page.
#numodelplotsetup(xcmmax: 4, ycmmax: 4)

#let qplot(xmin, xmax, ymin, ymax, f, caption) = align(center, {
  drawplot(
    xmin: xmin, xmax: xmax, ymin: ymin, ymax: ymax,
    xlabelqty: $t$, xlabelunit: "s", ylabelqty: $v$, ylabelunit: "m/s",
    addplot(f),
  )
  linebreak()
  caption
})
// The plots differ in width, so every row divides its own space.
#let row(..plots) = grid(columns: 3, column-gutter: 1fr, align: bottom, ..plots)

#stack(
  spacing: 1.5cm,
  row(
    qplot(0, 10, 0, 5, x => 0.5 * x)[Quadrant I],
    qplot(-10, 0, 0, 5, x => -0.5 * x)[Quadrant II],
    qplot(-10, 0, -5, 0, x => 0.5 * x)[Quadrant III],
  ),
  row(
    qplot(0, 10, -5, 0, x => -0.5 * x)[Quadrant IV],
    qplot(-5, 10, 0, 5, x => 0.05 * x * x)[I + II],
    qplot(-10, 0, -3, 3, x => 0.6 * (x + 5))[II + III],
  ),
  row(
    qplot(-5, 10, -5, 0, x => -0.05 * x * x)[III + IV],
    qplot(0, 10, -3, 3, x => 0.6 * x - 3)[IV + I],
    qplot(-5, 10, -3, 5, x => 0.5 * x)[All four],
  ),
)
