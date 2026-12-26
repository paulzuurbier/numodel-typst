// Manual of numodel-coach for Typst.  From the folder of the bundle:
//   typst compile --root . numodel-coach/numodel-coach-manual.typ

#import "../numodel/lib.typ": *
#import "lib.typ": *
#import "src/instruction.typ": html-of

#let version = toml("typst.toml").package.version

#set document(title: "The numodel-coach package for Typst", author: "Paul Zuurbier")
#set page("a4", margin: (x: 2.3cm, y: 2.2cm), numbering: "1")
#set text(font: "New Computer Modern", size: 10pt, lang: "en")
#set par(justify: true)
#set heading(numbering: "1.1")
#show heading: set block(above: 1.6em, below: 0.9em)
#show raw: set text(font: "DejaVu Sans Mono", size: 8pt)
#show link: set text(fill: rgb("#0050a0"))
#show ref: set text(fill: rgb("#0050a0"))
#set table(stroke: none, inset: (x: 5pt, y: 3.5pt), align: left + horizon)

#show: match-backgrounds

#let frame(body) = block(
  width: 100%, breakable: false, inset: 9pt, radius: 2pt, fill: luma(97%), stroke: 0.4pt + luma(50%), body,
)
#let rules(..cells) = {
  set par(justify: false)
  show table.cell.where(y: 0): strong
  block(breakable: false, table(inset: (x: 5pt, y: 4.5pt), align: left + top, table.hline(stroke: 0.6pt), ..cells, table.hline(stroke: 0.6pt)))
}
#let line = table.hline(stroke: 0.3pt)

#align(center)[
  #text(17pt)[The #text(font: "DejaVu Sans Mono", 15pt)[numodel-coach] package for Typst]

  Paul Zuurbier #h(1em) version #version
]

#v(0.5em)
#block(inset: (x: 1.5cm))[
  A model of numodel as a file that opens in CMA Coach 7 (`.cma7`).  Students get exactly the model of the text, without typing it
  over: the rules, the start values, the units and the instruction.  This is the Typst version of the LaTeX package of
  the same name, and makes the same files.
]

= Use

numodel does not need this module and does not load it.  Import it beside numodel:

#let ball-code = ```typ
#import "numodel-bundle/numodel/lib.typ": *
#import "numodel-bundle/numodel-coach/lib.typ": *

#let ball = newmodel("ball",
  mvar("T", $t$, 0, "s", 2, "system"),
  mvar("Dt", $d t$, "0.05", "s", 2, "system"),
  mvar("V", $v$, 0, "m/s", 3, "stock"),
  mvar("Y", $y$, 100, "m", 3, "stock"),
  mvar("G", $g$, -9.81, "m/s^2", 3, "constant"),
  mrule("V", "V + G * Dt"),
  mrule("Y", "Y + V * Dt"),
  mrule("T", "T + Dt"),
  mstop("Y <= 2"),
)

#coachmodel(ball, "free-fall")
#coachmodel(ball, "free-fall-graphic", mode: "graphic")
```
#let ball = eval(
  ball-code.text.slice(ball-code.text.position("newmodel("), ball-code.text.position("#coachmodel")),
  mode: "code", scope: (newmodel: newmodel, mvar: mvar, mrule: mrule, mstop: mstop),
)
#frame(ball-code)

The PDF now has two attachments, `free-fall.cma7` and `free-fall-graphic.cma7`.  Save them from the PDF reader and open
them in Coach.  The first one has these model rules and start values:

#frame(raw(plaintext(ball), block: true))

Not every reader shows the attachments of a PDF: Adobe Acrobat, Firefox and Okular do, many readers on a phone do not.  For files
beside the PDF, `coachfile` gives the contents of such a file, for an `asset` in a bundle:

#frame(```typ
#import "numodel-bundle/numodel-coach/lib.typ": coachfile
#import "lesson.typ": ball

#document("lesson.pdf")[#include "lesson.typ"]
#asset("coach/free-fall.cma7", coachfile(ball))
#asset("coach/free-fall-answers.cma7", coachfile(ball, blanks: "filled"))
```)
#frame(```sh
typst compile --features bundle --format bundle files.typ folder
```)

A bundle needs Typst 0.15, where it is still experimental, and is not in the web app of Typst.  The folder
`numodel-coach/examples` has a complete lesson in both ways.

= Arguments

`coachmodel(model, name, ...)` and `coachfile(model, ...)` take the same settings:

#rules(
  columns: (auto, auto, 1fr),
  [key], [default], [meaning],
  line,
  [`mode`], [`"text"`], [a text model, or `"graphic"` for a graphical model, see @graphic],
  [`graphic-style`], [`"edu"`], [every variable is an object of its own; with `"tight"` a flow that is one variable has the name and the formula of that variable],
  [`blanks`], [], [`"open"` makes a remark of every gap, `' F_w := ...`, for the student to complete in Coach; `"filled"` gives the answers.  `coachmodel` follows `numodelsetup(blanks: ...)`, `coachfile` has `"open"`.],
  [`switch`], [`auto`], [whether one may switch between the text and the graphical view in Coach: `true`, `false`, or `auto`, for a graphical model only.  Coach makes the text from the graphical model, so switching loses a text model.],
)

= What is in the file

- *The rules and the start values* are those of `plaintext`, in CoachTaal.  A row of `mruletext` becomes a remark.
- *The variables* are ready for the tables and graphs of Coach, with their units.  Coach shows two decimals, or as many as `decimals` in
  `mvar` says.  The range of an axis is the one that `diagrammodel` would give the computed values; without a
  stop condition nothing is computed, and the range is 0 to 10.
- *The angle unit* follows `angles` of the model.
- *The number of steps* is at most `maxiter` of the model; normally the stop condition ends the run.
- *The instruction*, `modelinstruction[...]` in the model, comes in the instruction window.  `modelinstructiontext(ball)` prints the same text in the document.
  Coach gets paragraphs, bold, italic, underlined, lists and simple formulas:

#let sample = [Voor de luchtweerstand geldt $F_"w" = k v^2$. Bepaal de *eindsnelheid* $v_"eind"$.]
#frame[
  ```typ
  modelinstruction[Voor de luchtweerstand geldt $F_"w" = k v^2$. Bepaal de *eindsnelheid* $v_"eind"$.]
  ```
  #v(0.3em)
  #raw(html-of(sample).html.replace("<body>", "").replace("</body>", ""), lang: "html", block: true)
]

  Tables, pictures and values that the document computes are left out, with a warning.

Whatever does not fit in Coach gives a warning.  Typst has none for packages, so it looks like
`unknown font family: numodel: coach, model ball: ...`.

= The graphical model <graphic>

#rules(
  columns: (auto, 1fr),
  [in the model], [in Coach],
  line,
  [`mrule("T", "T + Dt")`], [the time; its start value and step are in the settings of the model, with the stop condition],
  [`mrule("X", "X + A * Dt - B * Dt")`], [a stock with a flow for every term; Coach multiplies by the time step itself],
  [`- Q * Dt` in one stock, `+ Q * Dt` in another], [one flow between the two],
  [other rules], [auxiliaries; `c ? a : b` becomes an object with a condition],
  [variables without a rule], [constants],
  [`method: "rk4"`], [the method RK4, written as differential equations],
)

The objects stand where `graphicmodel` puts them in the same style, and in Coach they can be moved.  Every variable in a
formula gets an arrow to its object.

A stock rule with a term without the time step, such as `N + 1`, a condition in a stock rule, or two rules for one variable cannot
be drawn.  The file then has a text model, and a warning gives the reason.

Coach computes a text model as its rules say, with the method of Euler, so for `method: "rk4"` choose `mode: "graphic"`.  In a graphical
model Coach computes the auxiliaries from the stocks of the same step.  A text model in which such a rule comes _after_ the
stock uses the new value, so the two may differ a little.

= Differences from LaTeX

- There is no `dir`: with a bundle the folder is part of the name of the asset.  There is no `attach`: `coachmodel` always makes an attachment.
- The range of an axis does not follow the diagrams of the document, only the computed values.
- A condition within a condition is written out in the text model.

= Requirements

Typst 0.14.2 or later; tested with 0.14.2 and 0.15.1.  The folders `numodel`, `numodel-plot` and `numodel-coach` stay next to each
other.  To use the module without its path, copy the folder of the bundle to `typst/packages/local/numodel-coach/`#raw(version) in the data folder of your system,
put `numodel-coach/typst.toml` there in the place of `typst.toml`, and write

#frame(raw("#import \"@local/numodel-coach:" + version + "\": *", lang: "typ"))

CMA has not documented the format of its files.  The module fills in an empty activity that was saved by Coach 7.0, `empty.cma7`.
A later version of Coach may change the format.
