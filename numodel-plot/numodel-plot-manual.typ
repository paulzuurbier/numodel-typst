// Manual of numodel-plot for Typst.
//   typst compile --root . numodel-plot-manual.typ

#import "lib.typ"
#import "lib.typ": *

#let version = toml("typst.toml").package.version

#set document(title: "The numodel-plot package for Typst", author: "Paul Zuurbier")
#set page("a4", margin: (x: 2.3cm, y: 2.2cm), numbering: "1")
#set text(font: "New Computer Modern", size: 10pt, lang: "en")
#set par(justify: true)
#set heading(numbering: "1.1")
#show heading: set block(above: 1.6em, below: 0.9em)
#show raw: set text(font: "DejaVu Sans Mono", size: 8pt)
#show link: set text(fill: rgb("#0050a0"))
#show table.cell.where(y: 0): strong
#set table(stroke: none, inset: (x: 5pt, y: 3.5pt), align: left + horizon)

// The halos take the colour of the example frames.
#show: match-backgrounds

// Code with its own result.  The settings of an example stay inside it.
#let example(code, columns: 1) = {
  let result = numodelplotsetup()[#eval(code.text, mode: "markup", scope: dictionary(lib))]
  block(
    width: 100%, breakable: false, inset: 9pt, radius: 2pt,
    fill: luma(97%), stroke: 0.4pt + luma(50%),
    if columns == 2 {
      grid(columns: (1fr, auto), column-gutter: 1em, align: horizon, code, result)
    } else {
      code
      v(0.4em)
      align(center, result)
    },
  )
}
#let rules(..cells) = {
  set par(justify: false)
  block(breakable: false, table(table.hline(stroke: 0.6pt), ..cells, table.hline(stroke: 0.6pt)))
}

#align(center)[
  #text(17pt)[The #text(font: "DejaVu Sans Mono", 15pt)[numodel-plot] package for Typst]

  Paul Zuurbier #h(1em) version #version
]

#v(0.5em)
#block(inset: (x: 1.5cm))[
  Plots for physics teaching, on a grid of whole centimetres with a dot on every millimetre.
  The axes go where the data is, the labels are built from a quantity and a unit, and tick
  labels inside the plot stay readable through a halo.  This is the Typst version of the
  LaTeX package of the same name.
]

= Usage

Import the package at the top of the document, with the path to its folder:

```typ
#import "numodel-plot/lib.typ": *
```

A plot needs the limits of the data and a curve:

#example(columns: 2, ```typ
#drawplot(
  xmin: -5, xmax: 10,
  ymin: -3, ymax: 5,
  xlabelqty: $t$,
  xlabelunit: "s",
  ylabelqty: $v$,
  ylabelunit: "m/s",
  addplot(x => 0.5 * x),
)
```)

The ticks are always 1 cm apart.  Their value is 1, 2, 2.5 or 5 times a power of ten, as small as
possible while the axes fit in 12 cm by 10 cm, and the limits are rounded outward to whole ticks.
A plot stands in the line of text, like a word; use `align(center, ...)` or `figure(...)` to place it.

*Powers of ten.*  When the largest value on an axis is 1000 or more, or less than 1, its power of
ten (a multiple of three) moves to the unit in the label, as an SI prefix if there is one.  The
unit may already have a prefix: here $10^6$ and mega become tera.

#example(columns: 2, ```typ
#drawplot(
  xmin: 0, xmax: 10,
  ymin: 0, ymax: 5e7,
  xlabelqty: $m$, xlabelunit: "kg",
  ylabelqty: $E$, ylabelunit: "MJ/kg",
  xcmmax: 5, ycmmax: 5,
  addplot(x => 5e6 * x),
)
```)

*Your own labels.*  `xlabel` and `ylabel` take any content instead of a quantity and a unit.
Without a unit there is no place for a power of ten, so a large one is printed next to the axis.

#example(columns: 2, ```typ
#drawplot(
  xmin: 0, xmax: 8,
  ymin: 0, ymax: 35000,
  xlabel: [weeks], ylabel: [visitors],
  xcmmax: 4, ycmmax: 4,
  addplot(x => 12000 * calc.sqrt(x)),
)
```)

= What goes in a plot

The body is one or more of the elements below, separated by commas or, as in most examples here,
on their own lines between braces.

== Curves and points: `addplot`

The data is one of:

#rules(
  columns: (auto, 1fr),
  [data], [meaning],
  table.hline(stroke: 0.3pt),
  [`x => 0.5 * x`], [a function of $x$; it may return `none` to leave a gap],
  [`t => (calc.cos(t), calc.sin(t))`], [a path; give its range with `domain: (0, 2 * calc.pi)`],
  [`((0, 0), (1, 2), (2, 3))`], [points; numbers may be strings, also with a decimal comma],
  [`(0, 1, 2), (0, 2, 3)`], [all $x$ values, then all $y$ values],
)

Angles are in radians; write `calc.sin(x * 1deg)` for degrees.  A limit that is left out follows
from the points, as the upper limits in this example:

#example(```typ
#drawplot(
  xlabelqty: $t$, xlabelunit: "s", ylabelqty: $x$, ylabelunit: "m",
  xmin: 0, ycmmax: 5, legend-pos: "north west",
  {
    // rows of x and y, such as csv("measurements.csv")
    addplot(
      ((0.5, 0.2), (1, 0.4), (1.5, 1.2), (2, 1.8), (2.5, 3.2), (3, 4.3)),
      only-marks: true, mark: "x", mark-size: 3pt, legend: [measured],
    )
    addplot(x => 0.49 * x * x, color: rgb("#0072B2"), legend: [model])
  },
)
```)

The options are:

#rules(
  columns: (auto, auto, 1fr),
  [option], [default], [meaning],
  table.hline(stroke: 0.3pt),
  [`domain`], [`auto`], [range of a function, `(from, to)`; `auto` is the whole axis],
  [`samples`], [`200`], [number of points that are calculated of a function],
  [`color`], [`auto`], [colour of line and marks; `auto` is the colour of the text],
  [`stroke`], [`0.8pt`], [the line: `1.2pt + red`, `(dash: "dashed")`, or `none`],
  [`smooth`], [`false`], [a smooth curve through the points],
  [`mark`], [`none`], [`"*"` `"o"` `"x"` `"+"` `"-"` `"|"` `"asterisk"` `"square"` `"triangle"` `"diamond"`; the last three filled with a `*` behind the name],
  [`mark-size`], [`2pt`], [radius of a mark],
  [`mark-repeat`], [`1`], [a mark on every $n$th point only],
  [`only-marks`], [`false`], [no line],
  [`legend`], [`none`], [text in the legend, the same as `addlegendentry` after the plot],
  [`legend-mark-size`], [`auto`], [radius of the mark in the legend, for a series of tiny dots],
  [`name`], [`none`], [name for `fillbetween`],
)

== Areas: `fillbetween`

`fillbetween(a, b, domain: auto, fill: luma(85%), legend: none)` fills the area between two
boundaries.  Each is the `name` of a curve, a function, points, or a number for a horizontal
line.  Areas are drawn underneath the grid, so that the millimetre dots remain countable.

#example(```typ
#drawplot(
  xmin: 0, xmax: 6, ymin: 0, ymax: 4, ycmmax: 4,
  xlabelqty: $t$, xlabelunit: "s", ylabelqty: $v$, ylabelunit: "m/s",
  {
    addplot(x => 3.6 * calc.exp(-x / 3), name: "v")
    fillbetween("v", 0, domain: (1, 4), fill: rgb("#cfe5f5"))
    addnode((2.5, 0.8), $Delta x$)
  },
)
```)

== Text and drawings: `addnode` and `addoverlay`

`addnode((x, y), anchor: "center", sep: 1em / 3, halo: false)[text]` puts text at a point of the
plot.  `anchor` is the side of the text that is at the point: `"west"` puts the text to the
right of it.  For anything else there is `addoverlay`.  It takes a function that gets the
dimensions of the plot; its `point` turns axis coordinates into a position on paper.

#example(```typ
#drawplot(
  xmin: 0, xmax: 5, ymin: 0, ymax: 4, xcmmax: 5, ycmmax: 4,
  xlabelqty: $t$, xlabelunit: "s", ylabelqty: $x$, ylabelunit: "m",
  {
    addplot(x => 0.15 * x * x)
    addplot(x => 0.9 * x - 1.35, domain: (1.5, 5), stroke: 0.4pt)
    addnode((4, 2.25), anchor: "north west")[tangent]
    addoverlay(d => {
      let guide = stroke(paint: red, thickness: 0.6pt, dash: "dashed")
      place(line(start: (d.point)(3, 0), end: (d.point)(3, 1.35), stroke: guide))
      place(line(start: (d.point)(0, 1.35), end: (d.point)(3, 1.35), stroke: guide))
    })
  },
)
```)

= Settings

The keys below can be set in three ways:

```typ
#numodelplotsetup(xcmmax: 6)            // from here on
#numodelplotsetup(xcmmax: 6)[ ... ]     // only for the plots in this content
#drawplot(xcmmax: 6, ...)               // only for this plot
```

#rules(
  columns: (auto, auto, 1fr),
  [key], [default], [meaning],
  table.hline(stroke: 0.3pt),
  [`xcmmax`, `ycmmax`], [`12`, `10`], [largest width and height of the axes in cm],
  [`equal`], [`false`], [`true` gives both axes the same amount per centimetre, for a path such as $y$ against $x$],
  [`axis-label-format`], [`"ieee"`], [notation of the axis labels, see below],
  [`scale-format`], [`"prefix"`], [how a label shows its power of ten, see below],
  [`per-mode`], [`"power"`], [gives #qtyPlain("", "m/s"), while `"symbol"` gives #numodelplotsetup(per-mode: "symbol")[#qtyPlain("", "m/s")] and `"fraction"` gives #numodelplotsetup(per-mode: "fraction")[#qtyPlain("", "m/s")]],
  [`decimal-separator`], [`"comma"`], [or `"point"`],
  [`grid`], [`"mm-dots"`], [`none`, a stroke for all grid lines, or `(major: ..., minor: ...)`],
  [`ticks`], [], [`none`, a stroke, or one or more of `(stroke: 0.2pt, length: 1.5mm, minor: 0, minor-length: 1mm)`; `minor` is the number of ticks within a centimetre],
  [`axis`], [], [`none`, a stroke, or one or more of `(stroke: 0.4pt, tip: false)`; `tip: true` gives arrows],
  [`legend-pos`], [`"north east"`], [any corner, `"outer north east"`, or `(at: (0.5, 1), anchor: "north")` in fractions of the axes],
  [`halo`], [`auto`], [halos around the tick labels of an axis through the middle; or `true`, `false`],
  [`halo-color`], [`auto`], [the colour of the background, or a colour],
)

== Axis labels

#let label(format: "ieee", scale: "prefix", ymax: 5e7, unit: "MJ/kg") = context {
  calcplotdims(xmax: 1, ymax: ymax, ylabelqty: $E$, ylabelunit: unit, axis-label-format: format, scale-format: scale).ylabel
}
#let speed(format) = context calcplotdims(xmax: 1, ymax: 5, ylabelqty: $v$, ylabelunit: "m/s", axis-label-format: format).ylabel

#grid(
  columns: (auto, 1fr), column-gutter: 1.5em,
  rules(
    columns: 2,
    [`axis-label-format`], [],
    table.hline(stroke: 0.3pt),
    ..("ieee", "iso", "brackets", "qty-only", "unit-only").map(f => (raw("\"" + f + "\""), speed(f))).flatten(),
  ),
  rules(
    columns: (auto, auto, 1fr),
    [`scale-format`], [], [],
    table.hline(stroke: 0.3pt),
    [`"prefix"`], label(), [as an SI prefix; a power of ten if none fits],
    [`"exponent"`], label(scale: "exponent"), [all prefixes taken out],
    [`"input"`], label(scale: "input"), [the unit as you wrote it],
  ),
)

The labels on the right are those of an axis to $5 dot 10^7$ in MJ/kg.  With `"qty-only"` the
power of ten is printed next to the axis, since the label has no room for it.  A unit that is
itself not a multiple of three powers of ten, such as cm or hPa, is not scaled.

A unit is a string: `"m/s^2"`, `"kg m^2 s^-3"`, `"J/(kg K)"`, `"kWh"`, `"um"`.  The names of
siunitx work as well, between backticks because of the backslash:
#raw("`\\mega\\joule\\per\\kilo\\gram`").

== Grid, ticks and axes

A stroke may be given in part: `red`, `1pt` and `(dash: "dashed")` keep the rest as it was.

#example(```typ
#numodelplotsetup(xcmmax: 3, ycmmax: 3)
#let small = drawplot.with(
  xmin: 0, xmax: 10, ymin: 0, ymax: 5,
  xlabelqty: $t$, ylabelqty: $v$,
  addplot(x => 0.5 * x),
)
#small(grid: 0.2pt + gray)
#small(ticks: (stroke: 0.8pt + red, minor: 4))
#small(axis: (tip: true), grid: none)
#small(ticks: (minor: 9, stroke: none))
```)

The dots of the grid are exactly 1 mm apart, and there is one on every millimetre from the
beginning of an axis up to and including its end.  Print at 100 % to measure in the plot with a
ruler.  `mm-dots(paint: gray, thickness: 0.4pt)` is the same grid in another colour or size.

== Halos <halos>

When an axis runs through the middle of the plot, the grid and the curves pass behind its tick
labels.  These labels get a halo: a round line of 1.6pt along the outlines of the characters,
in the colour of the background and 80 % opaque.  There is no rectangular patch; between the
digits the curve remains visible.  Here two and a half times as large, on a yellow background:

#example(```typ
#block(fill: rgb("#ffef9f"), inset: 8pt, scale(250%, reflow: true, drawplot(
  xmin: -1, xmax: 1, ymin: -20, ymax: 20, xcmmax: 4, ycmmax: 2,
  addplot(x => 14 * calc.sin(12 * x) - 6, color: rgb("#D55E00")),
)))
```)

A plot takes the halo colour from the fill of the page.  Typst cannot tell a plot that it is
inside a coloured block, box or rectangle, unless the document starts with

```typ
#show: match-backgrounds
```

as this manual does.  Table cells with a fill are not noticed; set `halo-color` there.
Everything without a colour of its own (axes, ticks, dots, curves) follows the colour of the
text, so on a dark page it is enough to set `text(fill: white)`.

= Reference

/ `drawplot(..)`: draws a plot.  Limits: `xmin`, `xmax`, `ymin`, `ymax`.  Labels: `xlabelqty` and
  `xlabelunit`, or `xlabel`, and the same for $y$.  Every key of `numodelplotsetup`.  The body:
  `addplot`, `addlegendentry`, `fillbetween`, `addnode` and `addoverlay`.

/ `calcplotdims(..)`: the calculation without the drawing.  Takes the same arguments, except the
  body, and returns a dictionary with the rounded `xmin`, `xmax`, `ymin` and `ymax`, the size of the axes
  `xcm` and `ycm`, the value of a tick `xtickdistance` and `ytickdistance`, the labels `xlabel` and
  `ylabel`, the powers of ten `xscale` and `yscale`, and the place of the axes: `xaxis` is `"bottom"`,
  `"middle"` or `"top"`, `yaxis` is `"left"`, `"middle"` or `"right"`.  Use it inside `context`:
  #example(```typ
  #context {
    let d = calcplotdims(xmin: 0, xmax: 9.7, ymin: 0, ymax: 4.85)
    [#d.xcm cm wide, #d.ycm cm high, #d.ytickdistance per tick]
  }
  ```)

/ `qtyPlain(number, unit, prefix-mode: "input")`: a number with a unit for in the text, without a
  mantissa of 1.  Give the number as a string to keep its zeros and its power of ten.
  #example(```typ
  #qtyPlain("2.50e3", "m") #h(1cm)
  #qtyPlain("2.50e3", "m", prefix-mode: "combine-exponent") #h(1cm)
  #qtyPlain("1e3", "m", prefix-mode: "combine-exponent") #h(1cm)
  #qtyPlain("1", "km", prefix-mode: "extract-exponent")
  ```)

/ `unit-non-engineering(unit)`: whether the power of ten of a unit is not a multiple of three, as
  with cm, dL and hPa.  `pzuIfUnitNonEngTF(unit, yes, no)` chooses one of two values with it.

/ `numodelhalo()`: the halo colour that a plot would use here.  Use it inside `context`.

/ `mm-dots(paint: auto, thickness: 0.5pt)`: the stroke of the grid.

= Coming from LaTeX

#rules(
  columns: (1fr, 1fr),
  [LaTeX], [Typst],
  table.hline(stroke: 0.3pt),
  ```tex \numodelplotsetup{xcmmax=6}```, ```typ #numodelplotsetup(xcmmax: 6)```,
  ```tex \def\xmin{0} \def\xmax{10}```, ```typc xmin: 0, xmax: 10```,
  ```tex \def\xlabelqty{t} \def\xlabelunit{\s}```, ```typc xlabelqty: $t$, xlabelunit: "s"```,
  ```tex \def\xlabel{time}```, ```typc xlabel: [time]```,
  ```tex \addplot[domain=\xmin:\xmax]{0.5*x};```, ```typc addplot(x => 0.5 * x)```,
  ```tex \addplot coordinates {(0,0) (1,2)};```, ```typc addplot(((0, 0), (1, 2)))```,
  ```tex \addplot table[col sep=comma]{m.csv};```, ```typc addplot(csv("m.csv").slice(1))```,
  ```tex \addlegendentry{model}```, ```typc addlegendentry[model]```,
  ```tex \addplot[red] fill between[of=A and B];```, ```typc fillbetween("A", "B", fill: red)```,
  ```tex \node[anchor=west] at (axis cs:2,1) {P};```, ```typc addnode((2, 1), anchor: "west")[P]```,
  ```tex numodel/grid/.style={grid=major, grid style={gray, very thin}}```, ```typc grid: 0.2pt + gray```,
  ```tex numodel/ticks/.style={tick style={red}, minor tick num=4}```, ```typc ticks: (stroke: red, minor: 4)```,
  ```tex numodel/axis/.append style={axis line style={->}}```, ```typc axis: (tip: true)```,
  ```tex numodel/xticklabel halo/.style={}```, ```typc halo: false```,
  ```tex \calcplotdims \xcm```, ```typc calcplotdims(..).xcm```,
)

The plots look the same, with these exceptions:
- `xcmmax` and `ycmmax` are never exceeded;
- areas are underneath the grid instead of on top of it;
- a power of ten next to an axis never overlaps the axis label;
- labels on the $x$-axis that would overlap are thinned out;
- hours, minutes, days, degrees and percentages get a power of ten instead of an SI prefix:
  $10^3$ h, not kh;
- other options of pgfplots do not exist here; use `addoverlay` for what is missing.

= Requirements

Typst 0.14.2 or later; tested with 0.14.2 and 0.15.1.  No other packages.
