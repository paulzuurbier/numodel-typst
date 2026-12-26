# numodel for Typst

Numerical models for physics teaching, in [Typst](https://typst.app). You
write a model once: its variables, its rules and when it stops. The document
shows it as text and as a stock-and-flow diagram, computes it, and makes
graphs and tables of the results, so that all of them always agree.

This is the Typst version of the
[LaTeX packages of the same name](https://github.com/paulzuurbier/numodel).
Models go from one to the other as files.

| Module | Purpose | Manual |
|---|---|---|
| `numodel` | Declare a model, compute it (Euler or RK4), and show it as a text model, a Forrester diagram, graphs and tables. | [PDF](numodel/numodel-manual.pdf) |
| `numodel-plot` | Plots on a grid of whole centimetres with a dot on every millimetre. Part of `numodel`, also usable on its own. | [PDF](numodel-plot/numodel-plot-manual.pdf) |
| `numodel-coach` | Writes a model as a file for CMA Coach 7 (`.cma7`). Separate: `numodel` does not load it. | [PDF](numodel-coach/numodel-coach-manual.pdf) |

The packages are at version 0.1.0; breaking changes may still occur.

## Installation

The packages are not in Typst Universe yet. Clone this repository into the
folder of local packages. On Windows, in PowerShell:

```powershell
git clone https://github.com/paulzuurbier/numodel-typst "$env:APPDATA\typst\packages\local\numodel\0.1.0"
```

On Linux:

```sh
git clone https://github.com/paulzuurbier/numodel-typst ~/.local/share/typst/packages/local/numodel/0.1.0
```

On macOS:

```sh
git clone https://github.com/paulzuurbier/numodel-typst ~/Library/Application\ Support/typst/packages/local/numodel/0.1.0
```

Then every document can use it:

```typ
#import "@local/numodel:0.1.0": *
```

You can also put the repository in the folder of your document and import
`numodel/lib.typ` in it by its path. The folders `numodel` and `numodel-plot`
must stay next to each other.

Typst 0.14.2 or later is needed; tested with 0.14.2 and 0.15.1. There are no
other dependencies.

## Example

A ball falls from a height of 100 m:

```typ
#import "@local/numodel:0.1.0": *

#let ball = newmodel("ball",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, 0.1, "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 2, "stock"),
  mvar("Y", $y$, 100, "m", 3, "stock"),
  mvar("G", $g$, -9.81, "m/s^2", 3, "constant"),
  mrule("V", "V + G * Dt"),
  mrule("Y", "Y + V * Dt"),
  mrule("T", "T + Dt"),
  mstop("Y <= 0"),
)

#textmodel(ball)
#graphicmodel(ball)
#diagrammodel(ball, "T", "Y")

The ball lands after #mqty(ball.T, ball.T.value).
```

The text model is in English, in the style of XMILE, or in Dutch CoachTaal
with `#numodelsetup(syntax: "NL")`. More examples are in
[`numodel/examples`](numodel/examples).

## Plots only

`numodel-plot` draws curves and data without a model. Everything in it is
available through `numodel` as well.

```typ
#import "@local/numodel:0.1.0": *

#drawplot(
  xmin: 0, xmax: 10,
  ymin: 0, ymax: 20,
  xlabelqty: $t$, xlabelunit: "s",
  ylabelqty: $v$, ylabelunit: "m/s",
  addplot(x => 2 * x),
)
```

## Files for Coach 7

With `numodel-coach` the PDF gets the model as an attachment that opens in
Coach 7. It works by path, from a copy of this repository next to your
document:

```typ
#import "numodel-typst/numodel/lib.typ": *
#import "numodel-typst/numodel-coach/lib.typ": *

#coachmodel(ball, "free-fall")
```

CMA has not documented the format of these files, so a later version of Coach
may change it.

## From and to LaTeX

`readmodel(read("ball.tex"))` reads a model that was written by
`\exportmodel` of the LaTeX package or saved by the web app
[Modelleren](https://modelleren.toetswikkels.nl). `exportmodel(ball)` writes
one. The manual of `numodel` has a table with every LaTeX command and its
counterpart in Typst.

## Tests

```sh
texlua numodel/tests/run.lua
typst compile --root . numodel-coach/tests/test.typ coach-test.pdf
```

The first command tests `numodel` and `numodel-plot`; `lua` works as well as
`texlua`. If `typst` is not on the path, add its location to that command.

## Bug reports

<https://github.com/paulzuurbier/numodel-typst/issues>

## License

[LaTeX Project Public License 1.3c](LICENSE) or later. This work has the LPPL
maintenance status `maintained`; the Current Maintainer is Paul Zuurbier.
