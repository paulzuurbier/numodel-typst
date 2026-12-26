// A model as a Coach 7 activity: the empty activity of empty.cma7, as
// Coach 7.0 saved it, with the model filled in.

#import "../../numodel/src/expr.typ": fail
#import "../../numodel/src/model.typ": first-step, warn
#import "../../numodel/src/number.typ": clean
#import "../../numodel/src/plaintext.typ": plain-names, plain-unit, plaintext
#import "../../numodel/src/setup.typ": current
#import "../../numodel/src/value.typ": data-of
#import "../../numodel/src/words.typ": words-of
#import "../../numodel-plot/src/number.typ": logb, pow10
#import "cma.typ": byte-field, changed, changed-file, int-field, long-text, number-field, records, text-fields, written
#import "graphic.typ": graphic-xml
#import "instruction.typ": instruction-of

#let empty = read("../empty.cma7", encoding: none)

// The range that a diagram of these values has: whole ticks of 1, 2, 2.5
// or 5 times a power of ten.  None when there is none.
#let axis-range(low, high) = {
  if low == none or high == none or low != low or high != high or low == -float.inf or high == float.inf { return none }
  if low == high {
    if low == 0 { return none }
    (low, high) = (calc.min(0, low), calc.max(0, high))
  }
  let size = pow10(logb(high - low))
  let s = (high - low) / size
  let tick = clean(size * if s <= 1 { 0.1 } else if s <= 2 { 0.2 } else if s <= 2.5 { 0.25 } else if s <= 5 { 0.5 } else { 1 })
  (clean(calc.floor(low / tick + 1e-9) * tick), clean(calc.ceil(high / tick - 1e-9) * tick))
}

#let one-of(what, value, choices) = {
  if value not in choices { fail("Coach: ", what, " is ", choices.map(repr).join(", ", last: " or "), ", not ", repr(value)) }
}

/// A model as the contents of a .cma7 file (bytes), for #asset in a
/// bundle or for pdf.attach:
///   #asset("free-fall.cma7", coachfile(ball))
#let coachfile(
  model,
  mode: "text", // or "graphic"
  graphic-style: "edu", // or "tight": a flow that is one variable has its name
  blanks: "open", // gaps for the student; or "filled"
  switch: auto, // may one switch between text and graphical in Coach?
) = {
  let data = data-of(model, "coachfile")
  one-of("mode", mode, ("text", "graphic"))
  one-of("graphic-style", graphic-style, ("edu", "tight"))
  one-of("blanks", blanks, ("open", "filled"))
  one-of("switch", switch, (auto, true, false))
  let words = words-of("NL")
  let names = plain-names(data.vars, data.name)
  let ranges = data.vars.pairs().map(((n, v)) => {
    let (low, high) = (model.at(n).min, model.at(n).max)
    // In Coach a variable without a start value begins at 0.
    if low != none and first-step(data, v) == 1 { (low, high) = (calc.min(0, low), calc.max(0, high)) }
    ((n): axis-range(low, high))
  }).join(default: (:))

  let xml = none
  if mode == "graphic" {
    let problems
    (xml, problems) = graphic-xml(data, names, ranges, words, style: graphic-style, open: blanks == "open")
    if xml == none { warn("Coach, model ", data.name, ": it is written as a text model, since ", problems.join("; ")) }
  }
  if xml == none and data.settings.method == "rk4" {
    warn(
      "Coach, model ", data.name, " has method rk4, but Coach computes a text model with Euler and gets other values; mode: \"graphic\" has RK4",
    )
  }

  let variables = if xml != none {
    // Coach makes the list from the objects.
    (int-field("Number", 0),)
  } else {
    (int-field("Number", data.vars.len()),) + for (i, (n, v)) in data.vars.pairs().enumerate() {
      let k = str(i + 1)
      let (low, high) = if ranges.at(n) == none { (0, 10) } else { ranges.at(n) }
      text-fields("Name" + k, names.at(n))
      text-fields("Label" + k, names.at(n))
      text-fields("Unit" + k, plain-unit(v.atoms))
      (number-field("Min" + k, low), number-field("Max" + k, high))
      (byte-field("Decimals" + k, if v.decimals == none { 2 } else { calc.min(v.decimals, 255) }),)
    }
  }
  let flag(x) = bytes((if x { 1 } else { 0 },))
  let switch = if switch == auto { xml != none } else { switch }
  let changes = (
    Description: old => changed(old, (CanSwitchModelModes: flag(switch), AngleUnits: flag(data.settings.angles == "degrees"))),
    GrModMain: old => changed(old, (Mode: flag(xml == none))),
    ModelBody: long-text(plaintext(model, part: "rules", blanks: blanks)),
    ModelInit: long-text(plaintext(model, part: "start", blanks: blanks)),
    VarList: written(variables),
    ModelXML: old => long-text(if xml != none { xml } else {
      // A text model has its own time step; what counts is the number of
      // steps, (stop - start)/step + 1.
      let settings = str(records(old).first().value.slice(4))
      for (key, value) in (start: 0, stop: data.settings.maxiter - 1, step: 1) {
        settings = settings.replace(regex("<" + key + ">[^<]*</" + key + ">"), "<" + key + ">" + str(value) + "</" + key + ">", count: 1)
      }
      settings
    }),
  )
  let instruction = instruction-of(data)
  if instruction != none {
    changes.insert("NewText\u{0}Instructie", long-text(instruction.text))
    changes.insert("HTMLText\u{0}Instructie", long-text(instruction.html))
  }
  changed-file(empty, changes)
}

/// The same file as an attachment of the pdf, where this stands:
///   #coachmodel(ball, "free-fall")
///   #coachmodel(ball, "free-fall-graphic", mode: "graphic")
#let coachmodel(
  model,
  name, // of the file; .cma7 comes after it by itself
  mode: "text",
  graphic-style: "edu",
  blanks: auto, // as in numodelsetup
  switch: auto,
) = {
  let _ = data-of(model, "coachmodel")
  if type(name) != str or name == "" { fail("give coachmodel a name for the file: coachmodel(", model.numodel.name, ", \"free-fall\")") }
  let file = if name.contains(".") { name } else { name + ".cma7" }
  context {
    // With a slash the name does not get the folder of this file.
    let blanks = if blanks == auto { current((:)).blanks } else { blanks }
    pdf.attach(
      "/" + file, coachfile(model, mode: mode, graphic-style: graphic-style, blanks: blanks, switch: switch),
      mime-type: "application/octet-stream", description: "Coach 7 model " + name,
    )
  }
}
