// The languages of the text model.  A syntax is a dictionary, so a
// document can bring its own: numodelsetup(syntax: (if: "SI", ...)); what
// it leaves out is taken from English.

#let EN = (
  "if": "IF", then: "THEN", "else": "ELSE", endif: "ENDIF", stop: "STOP",
  "and": "AND", "or": "OR", "not": "NOT",
  sign: "SIGN", abs: "ABS", sqrt: "SQRT", exp: "EXP", ln: "LN", log10: "LOG10",
  sin: "SIN", cos: "COS", tan: "TAN", asin: "ARCSIN", acos: "ARCCOS", atan: "ARCTAN",
  min: "MIN", max: "MAX", int: "INT", round: "ROUND", fact: "FACT",
  rand: "RANDOM(0, 1)", randint: "RANDINT", pi: "PI",
  model: "model", start: "initial values", point: "model point", diagram: "diagram",
  next-page: "Continued on next page", continued: "(Continued)",
  rules: "Model rules", start-values: "Initial values", // plaintext
  decimal-separator: "point",
)
// CoachTaal.
#let NL = (
  "if": "Als", then: "Dan", "else": "Anders", endif: "EindAls", stop: "Stop",
  "and": "EN", "or": "OF", "not": "NIET",
  sign: "Teken", abs: "Abs", sqrt: "Sqrt", exp: "Exp", ln: "Ln", log10: "Log",
  sin: "Sin", cos: "Cos", tan: "Tan", asin: "Arcsin", acos: "Arccos", atan: "Arctan",
  min: "Min", max: "Max", int: "Entier", round: "Round", fact: "Fac",
  rand: "Rand", randint: "RandInt", pi: "Pi",
  model: "model", start: "startwaarden", point: "modelpunt", diagram: "diagram",
  next-page: "Wordt vervolgd op volgende pagina", continued: "(Vervolg)",
  rules: "Modelregels", start-values: "Startwaarden",
  decimal-separator: "comma",
)
// The rules as they were typed.
#let FPEVAL = EN + (stop: "stop:", model: "model (l3fp)", verbatim: true)

#let syntaxes = (EN: EN, NL: NL, FPEVAL: FPEVAL)
#let syntax-names = (
  en: "EN", english: "EN", xmile: "EN",
  nl: "NL", dutch: "NL", coachtaal: "NL",
  fpeval: "FPEVAL", l3fp: "FPEVAL",
)

// The words of a syntax setting; auto follows the language of the text
// (needs context).
#let words-of(syntax) = {
  if syntax == auto { syntax = if text.lang == "nl" { "NL" } else { "EN" } }
  if type(syntax) == dictionary { return EN + syntax }
  syntaxes.at(syntax-names.at(lower(syntax)))
}

// The types of a variable, also with the names of CoachTaal.
#let types = (
  stock: "stock", constant: "constant", aux: "aux", system: "system",
  voorraad: "stock", constante: "constant", hulp: "aux", systeem: "system",
)
