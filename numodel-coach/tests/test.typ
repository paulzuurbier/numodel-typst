// Regression tests of numodel-coach.  They pass when this file compiles,
// from the folder of the bundle:
//   typst compile --root . numodel-coach/tests/test.typ
//
// The folder latex has models from the tests of the LaTeX package and the
// files that the LaTeX package makes of them; these are the same to the
// last byte.

#import "../../numodel/lib.typ": *
#import "../lib.typ": coachfile, coachmodel
#import "../src/cma.typ": cp1252, extended, records, utf16
#import "../src/coach.typ": axis-range
#import "../src/graphic.typ": number-text
#import "../src/instruction.typ": html-of

#let same(a, b) = assert.eq(a, b)

= The files of LaTeX

#let forms = (
  text: (:), filled: (blanks: "filled", switch: true), edu: (mode: "graphic"),
  tight: (mode: "graphic", graphic-style: "tight", switch: false),
)
#for name in (
  "c001.text", "c002.text", "c003.text", "c004.text", "c004.filled", "c005.text", "c006.edu", "c006.tight", "c006c.edu",
  "c007.edu", "c007u.tight", "c008.tight", "c009.edu",
) {
  let (model, form) = name.split(".")
  let made = coachfile(readmodel(read("latex/" + model + ".tex")), ..forms.at(form))
  assert(made == read("latex/" + name + ".cma7", encoding: none), message: name + " is not the file that LaTeX makes")
}

= Texts and numbers

#same(array(utf16("aΔ\u{1d6e5}")), (0x61, 0, 0x94, 0x03, 0x35, 0xd8, 0xe5, 0xde))
#same(array(cp1252("é€Δ")), (0xe9, 0x80, 0x3f))
#same(array(extended(-9.5)), (0, 0, 0, 0, 0, 0, 0, 0x98, 0x02, 0xc0))
#same(array(extended(0)), (0,) * 10)
#same(
  (0, 100, -9.81, 0.00001, 6.02e23, 123456789012345, 0.1 + 0.2, 1e15, 2.5).map(number-text),
  ("0", "100", "-9,81", "1e-05", "6,02e+23", "123456789012000", "0,3", "1e+15", "2,5"),
)
#same(axis-range(-43.7, 0), (-45.0, 0.0))
#same(axis-range(0.05, 0.05), (0.0, 0.05))
#same(axis-range(0, 0), none)
#same(axis-range(0, float.inf), none)

= The instruction

#let html(body) = html-of(body).html
#same(html[Een *vette* en _schuine_ tekst, "geciteerd" & #underline[klaar].], "<body><p>Een <b>vette</b> en <i>schuine</i> tekst, “geciteerd” &amp; <u>klaar</u>.</p></body>")
#same(html[Eén.\ Twee.

  Drie.], "<body><p>Eén.<br> Twee.</p><p>Drie.</p></body>")
#same(
  html[Opdrachten:
    + eerste
      - a
      - b
    + tweede

    Klaar.],
  "<body><p>Opdrachten:</p><ol><li>eerste<ul><li>a</li><li>b</li></ul></li><li>tweede</li></ol><p>Klaar.</p></body>",
)
#same(html[$F_"res" = -k v^2 + m g$], "<body><p><i>F</i><sub>res</sub> = −<i>kv</i><sup>2</sup> + <i>mg</i></p></body>")
#same(html[$E = 1/2 m v^2$ en $a = (F_1 - F_2)/(2 m)$], "<body><p><i>E</i> = 1/2 <i>mv</i><sup>2</sup> en <i>a</i> = (<i>F</i><sub>1</sub> − <i>F</i><sub>2</sub>)/(2<i>m</i>)</p></body>")
#same(html[$sqrt(2 g h) <= 3$, $Delta t = 5 "s"$, $sin(alpha) dot x$], "<body><p>√(2<i>gh</i>) ≤ 3, Δ<i>t</i> = 5 s, sin(α)·<i>x</i></p></body>")
#same(html-of[Neem $v < 3$.\ Zie:
  - één
  - twee].text, "Neem v < 3.\n Zie:\n- één\n- twee")
#same(html[], "<body></body>")

= The graphical model

// What stands in the ANSI copy of the XML: tag -> the texts, in order.
#let found(file, tag) = {
  let xml = str(records(records(file.slice(16)).find(r => r.name == "ModelXML").value).first().value.slice(4))
  xml.matches(regex("<" + tag + ">([^<]*)</" + tag + ">")).map(m => m.captures.first())
}
#let model(..parts) = newmodel("m",
  mvar("T", $t$, 0, "s", 2, "system"), mvar("Dt", $d t$, 1, "s", 2, "system"), mvar("N", $N$, 10, "", 2, "stock"),
  mvar("G", $g$, none, "1/s", 2, "aux"), mvar("I", $i$, 2, "1/s", 2, "constant"), mvar("K", $k$, 0.1, "1/s", 2, "constant"),
  mrule("G", "K * N"), mrule("N", "N + G * Dt + I * Dt"), ..parts, mrule("T", "T + Dt"), mstop("T >= 5"),
)
// Two flows into one stock have valves apart from one another ...
#for style in ("edu", "tight") {
  let file = coachfile(model(), mode: "graphic", graphic-style: style)
  let places = found(file, "flowctrlx").zip(found(file, "flowctrly"))
  same(places.len(), 2)
  same(places.dedup().len(), 2)
}
// ... and a variable that is one of them, but is used elsewhere as well,
// has a place of its own.
#let file = coachfile(model(mvar("H", $h$, none, "1/s", 2, "aux"), mrule("H", "2 * G")), mode: "graphic", graphic-style: "tight")
#same(found(file, "label").filter(x => not x.starts-with("Relatie")), ("t", "N", "g", "k", "h", "Stroom_1", "i"))
#same(found(file, "label").len(), found(file, "x").len() - 2 * found(file, "label").filter(x => x.starts-with("Relatie")).len())
// A whole rule in parentheses is a condition as well; one inside a sum is
// not to be drawn as a stock.
#same(found(coachfile(model(mrule("G", "(N > 3 ? K : 0)", replace: true)), mode: "graphic"), "condition").filter(x => x != ""), ("N &gt; 3",))

= In the pdf

#coachmodel(model(), "model")
#coachmodel(model(), "model-graphic", mode: "graphic", graphic-style: "tight", blanks: "filled", switch: false)

All tests passed.
