// Mistakes in a document, each with the message it must give.  run.lua
// compiles this file once for every case and looks for the message:
//   typst compile --root . --input case=0 numodel/tests/errors.typ

#import "../lib.typ": *

#let model(..parts) = newmodel("m",
  mvar("T", $t$, 0, "s", 2, "system"), mvar("Dt", $d t$, 0.5, "s", 2, "system"), mvar("V", $v$, 0, "m/s", 3, "stock"),
  mrule("V", "V + 9.81 * Dt"), mrule("T", "T + Dt"), mstop("T >= 2"), ..parts,
)

#let cases = (
  // An expression.
  "\"Q\" is not a variable of this model": () => model(mrule("V", "V + Q")),
  "model m, rule for V: unknown function \"sinus\"": () => model(mrule("V", "sinus(V)")),
  "a \")\" is missing": () => model(mrule("V", "(V + 1")),
  "write a decimal number with a point": () => model(mrule("V", "V + 0,5")),
  "write the expression as a string": () => model(mrule("V", $v$)),
  "after \"?\" a \":\" is missing": () => model(mrule("V", "V > 1 ? 2")),
  "round() cannot have 3 arguments": () => model(mrule("V", "round(1, 2, 3)")),
  // A declaration.
  "there is no mvar for it": () => model(mrule("Q", "1")),
  "this name has a meaning of its own": () => model(mvar("pi", $pi$, 3, "", 1, "constant")),
  "cannot be the name of a variable": () => model(mvar("a b", $a$, 3, "", 1, "constant")),
  "unknown type \"stok\"": () => model(mvar("S", $s$, 3, "", 1, "stok")),
  "decimals is a whole number": () => model(mvar("S", $s$, 3, "", 1, "stock", decimals: 1.5)),
  "is no part of a model": () => model("V := 3"),
  "has no setting engine": () => newmodel("m", engine: "lua"),
  "give newmodel a name first": () => newmodel(mstop("1")),
  "unknown unit macro \\meters": () => model(mvar("S", $s$, 3, "\\meters", 1, "stock")),
  // A copy.
  "model m has several rules for V; replace needs exactly one": () => model(mrule("V", "1"), mrule("V", "2", replace: true)),
  "model m has no rule for Dt to replace": () => model(mrule("Dt", "2", replace: true)),
  "model m has no rule for Dt to place a rule before": () => model(mrule("V", "2", before: "Dt")),
  "model m has no rule for Dt to remove": () => model(mremoverule("Dt")),
  "copymodel needs a model made with newmodel: write copymodel(ball), without quotes": () => copymodel("ball", "c"),
  "copymodel: model m has no variable Q": () => copymodel(model(), "c", Q: 1),
  "give copymodel a name for the copy": () => copymodel(model(), mstop("1")),
  // Values.
  "mstepat: T never reaches 5 in model m; its last value is 2": () => mstepat(model(), "V", T: 5),
  "mstep: model m has no step 9; its steps are 0 to 4": () => mstep(model(), "V", 9),
  "is not computed, since it has no stop condition": () => mstep(newmodel("n", mvar("A", $a$, 1, "", 1, "stock")), "A", 0),
  "mstep: model m has no variable \"Q\"; it has T, Dt, V": () => mstep(model(), "Q", 0),
  // Runge-Kutta.
  "model m cannot be computed with method: \"rk4\"": () => copymodel(model(), "m", mrule("V", "-V", replace: true), method: "rk4"),
  "there is no method \"heun\"": () => copymodel(model(), "m", method: "heun"),
  // What a document asks for.
  "blanks cannot be \"dicht\"; use \"open\" or \"filled\"": () => numodelsetup(blanks: "dicht"),
  "unknown setting \"maxiter\"": () => numodelsetup(maxiter: 5),
  "there is no syntax \"FR\"": () => textmodel(model(), syntax: "FR"),
  "diagram-style cannot be \"plain\"": () => graphicmodel(model(), diagram-style: "plain"),
  "diagrammodel: style is": () => diagrammodel(model(), "T", "V", style: "dots"),
  "diagrammodel needs names for both axes": () => diagrammodel(model(), "T"),
  "tablemodel: steps is a range": () => tablemodel(model(), "T", steps: "0..5"),
  "textmodel needs a model made with newmodel": () => textmodel("m"),
  // LaTeX.
  "is no variable of model b": () => readmodel("\\newmodelprefix{b}\\mvar{V}{v}{1}{}{2}{stock}\\mrule{V}{\\bV + \\myK}"),
  "there is no \\newmodelprefix in this text": () => readmodel("\\documentclass{article}"),
  "this text has several models; name one of a, b": () => readmodel("\\newmodelprefix{a}\\newmodelprefix{b}"),
  "a name in LaTeX has letters only": () => exportmodel(model(), name: "m2"),
)

#if "case" in sys.inputs { (cases.values().at(int(sys.inputs.case)))() }
