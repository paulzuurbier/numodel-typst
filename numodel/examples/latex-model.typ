// A model written by \exportmodel of the LaTeX package numodel, or saved
// by a program that uses the same files, in a Typst document.
//
//   typst compile --root ../.. latex-model.typ
//
// The other way round, a Typst model as such a file:
//   typst query --root ../.. latex-model.typ "<slow>" --field value --one

#import "../lib.typ": *

#set text(font: "New Computer Modern")

#let jump = readmodel(read("skydiver.tex"))
#modelinstructiontext(jump)

#textmodel(jump)
#align(center, graphicmodel(jump))
#diagrammodel(jump, "T", "V", ycmmax: 6)

The highest speed is #mqty(jump.V, jump.V.max), and the landing is at #mqty(jump.V, jump.V.value).

// A copy with changes, for a plain-text program and as a LaTeX file.
#let slow = copymodel(jump, "slow", mrule("K", "H < 800 ? 14 : 0.24", replace: true, multiline: true))
The same model for Coach, with the parachute opened at 800 m:
#raw(plaintext(slow, syntax: "NL"), block: true)
#metadata(exportmodel(slow)) <slow>
