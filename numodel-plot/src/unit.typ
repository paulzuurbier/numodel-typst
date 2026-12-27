// Units and quantities: the part of siunitx that the axis labels need.
//
// A unit is written as a string, in any of these forms:
//   "m/s^2"   "kg m^2 s^-3"   "J/(kg K)"   "kWh"      symbols
//   `\mega\joule\per\kilo\gram`   "mega joule per kilo gram"   siunitx
// Parsing gives a list of atoms (prefix, symbol, power).  Content is
// taken as it is, but then has no prefix to calculate with.

#import "number.typ": digits, thin-space

#let prefix-powers = (
  quecto: -30, ronto: -27, yocto: -24, zepto: -21, atto: -18, femto: -15,
  pico: -12, nano: -9, micro: -6, milli: -3, centi: -2, deci: -1,
  deca: 1, deka: 1, hecto: 2, kilo: 3, mega: 6, giga: 9, tera: 12,
  peta: 15, exa: 18, zetta: 21, yotta: 24, ronna: 27, quetta: 30,
)
#let prefix-symbols = (
  "-30": "q", "-27": "r", "-24": "y", "-21": "z", "-18": "a", "-15": "f",
  "-12": "p", "-9": "n", "-6": "μ", "-3": "m", "-2": "c", "-1": "d",
  "0": "", "1": "da", "2": "h", "3": "k", "6": "M", "9": "G", "12": "T",
  "15": "P", "18": "E", "21": "Z", "24": "Y", "27": "R", "30": "Q",
)
#let prefix-key(power) = str(power).replace("\u{2212}", "-")
// As typed: also the letter u and the micro sign for μ.
#let typed-prefixes = {
  for (key, symbol) in prefix-symbols { if symbol != "" { ((symbol): int(key)) } }
  ("u": -6, "\u{b5}": -6)
}

// siunitx's names, without the backslash.
#let unit-names = (
  metre: "m", meter: "m", gram: "g", second: "s", ampere: "A", kelvin: "K",
  mole: "mol", candela: "cd", becquerel: "Bq", degreeCelsius: "°C",
  celsius: "°C", coulomb: "C", farad: "F", gray: "Gy", hertz: "Hz",
  henry: "H", joule: "J", katal: "kat", lumen: "lm", lux: "lx",
  newton: "N", ohm: "Ω", pascal: "Pa", radian: "rad", siemens: "S",
  sievert: "Sv", steradian: "sr", tesla: "T", volt: "V", watt: "W",
  weber: "Wb", astronomicalunit: "au", bel: "B", dalton: "Da", day: "d",
  electronvolt: "eV", hectare: "ha", hour: "h", litre: "L", liter: "L",
  minute: "min", neper: "Np", tonne: "t", arcminute: "′", arcsecond: "″",
  degree: "°", percent: "%", bar: "bar",
)
// Symbols that are typed differently from how they are printed.
#let typed-symbols = ("l": "L", "\u{2126}": "Ω", "℃": "°C", "degC": "°C", "deg": "°")
// Units that take no SI prefix: 5000 h is 5 · 10³ h, not 5 kh.
#let bare-units = (
  "min", "h", "d", "°", "′", "″", "°C", "%", "ha", "au", "u", "atm", "mmHg",
)
#let unit-symbols = unit-names.values() + bare-units

#let atom(symbol, prefix: 0, joined: false) = (
  prefix: prefix,
  symbol: symbol,
  power: 1,
  scalable: symbol in unit-symbols and symbol not in bare-units,
  joined: joined, // written without a space, as the h of kWh
)

// "km" -> kilo metre; none when it is not a prefix with a unit.  The
// names (metre) count only for a whole word: "meters" is not "m s".
#let single-unit(word, names: true) = {
  let word = if names and word.starts-with("kilogram") { "kg" } else { word }
  let symbol(w) = {
    let s = if names { unit-names.at(w, default: w) } else { w }
    let s = typed-symbols.at(s, default: s)
    if s in unit-symbols { s }
  }
  // The whole word first: min, Pa and cd are units, not prefixed ones.
  let whole = symbol(word)
  if whole != none { return atom(whole) }
  for (prefix, power) in typed-prefixes {
    if word.starts-with(prefix) {
      let s = symbol(word.slice(prefix.len()))
      if s != none and s not in bare-units { return atom(s, prefix: power) }
    }
  }
}

// One word to atoms.  "Nm" and "kWh" are products; anything unknown
// ("rpm") is printed as it is and never gets a prefix.
#let word-units(word, names: true) = {
  let one = single-unit(word, names: names)
  if one != none { return (one,) }
  let letters = word.clusters()
  for n in range(letters.len() - 1, 0, step: -1) {
    let head = single-unit(letters.slice(0, n).join(), names: false)
    if head == none { continue }
    let tail = word-units(letters.slice(n).join(), names: false)
    if tail.all(a => a.symbol in unit-symbols) {
      tail.first().joined = true
      return (head,) + tail
    }
  }
  (atom(word),)
}

#let superscripts = (
  "⁰": "0", "¹": "1", "²": "2", "³": "3", "⁴": "4", "⁵": "5", "⁶": "6",
  "⁷": "7", "⁸": "8", "⁹": "9", "⁻": "-", "⁺": "", "\u{2212}": "-",
)

#let parse-unit(unit) = {
  if unit == none { return () }
  if type(unit) == content and unit.func() != raw { return ((content: unit),) }
  let text = if type(unit) == str { unit } else { unit.text }
  for (from, to) in superscripts { text = text.replace(from, to) }
  let macros = text.contains("\\")
  text = text.replace("\\%", "percent").replace("\\", " ")

  let atoms = ()
  let prefix = none // \kilo, waiting for its unit
  let power = 1 // \square, waiting for its unit
  let per = false // \per or /: holds for the next unit only
  let per-group = false // /( ... ): holds up to the closing parenthesis
  let token = regex("([/()])|([\p{L}°%‰′″]+)(?:\^?\{?([+-]?\d+(?:\.\d+)?)\}?)?")
  for match in text.matches(token) {
    let (operator, word, exponent) = match.captures
    let exponent = if exponent == none { 1 } else { float(exponent) }
    if operator == "/" or word == "per" {
      per = true
    } else if operator == "(" {
      (per-group, per) = (per, false)
    } else if operator == ")" {
      per-group = false
    } else if word in ("square", "cubic", "raiseto") {
      power = (square: 2, cubic: 3, raiseto: exponent).at(word)
    } else if word in ("squared", "cubed", "tothe") {
      assert(atoms.len() > 0, message: "numodel-plot: \"" + word + "\" needs a unit in front of it")
      atoms.last().power *= (squared: 2, cubed: 3, tothe: exponent).at(word)
    } else if word in prefix-powers {
      prefix = prefix-powers.at(word)
    } else {
      let new = word-units(word)
      assert(
        not macros or new.all(a => a.symbol in unit-symbols),
        message: "numodel-plot: unknown unit macro \\" + word,
      )
      if prefix != none { new.first().prefix = prefix }
      new.last().power = power * exponent
      if per or per-group {
        new = new.map(a => {
          a.power *= -1
          a
        })
      }
      atoms += new
      (prefix, power, per) = (none, 1, false)
    }
  }
  atoms
}

// Net power of ten of all prefixes: -2 for cm, -4 for cm², 0 for cm/cs.
#let prefix-exponent(atoms) = {
  atoms.map(a => if "content" in a { 0 } else { a.prefix * a.power }).sum(default: 0)
}

// Whether that power of ten is not a multiple of three (cm, dL, hPa).
// Such a unit states its own order of magnitude, so its axis is not scaled.
#let non-engineering(atoms) = {
  let e = prefix-exponent(atoms)
  e != 3 * calc.floor(e / 3)
}

// Fold 10^exponent into the prefix of the first atom; none when no prefix
// fits.  10^6 m² -> km², 10^6 MJ/kg -> TJ/kg, but 10^3 m² has none.
#let fold-exponent(atoms, exponent, engineering: true) = {
  if atoms == () or "content" in atoms.first() { return none }
  let first = atoms.first()
  let target = exponent / first.power + first.prefix
  if target != calc.round(target) { return none }
  let target = int(target)
  if target != 0 and engineering and calc.rem(target, 3) != 0 { return none }
  if prefix-key(target) not in prefix-symbols { return none }
  if target != first.prefix and not first.scalable { return none }
  atoms.first().prefix = target
  atoms
}

// All prefixes out, the kilo of kilogram excepted: (atoms, power of ten).
#let extract-prefixes(atoms) = {
  let exponent = 0
  let bare = atoms.map(a => {
    if "content" not in a { a.prefix = if a.symbol == "g" { 3 } else { 0 } }
    a
  })
  (bare, prefix-exponent(atoms) - prefix-exponent(bare))
}

// ----- Printing -----

#let atom-content(a, power) = {
  if "content" in a { return a.content }
  let name = math.upright(prefix-symbols.at(prefix-key(a.prefix)) + a.symbol)
  if power == 1 { name } else {
    let p = calc.abs(power)
    let p = if p == calc.round(p) { int(p) } else { p }
    math.attach(name, t: (if power < 0 { "\u{2212}" }) + str(p))
  }
}

#let product(atoms, power: a => a.at("power", default: 1)) = {
  for (i, a) in atoms.enumerate() {
    if i > 0 and not a.at("joined", default: false) { thin-space }
    atom-content(a, power(a))
  }
}

#let unit-content(atoms, per-mode) = {
  let below = atoms.filter(a => "power" in a and a.power < 0)
  if per-mode == "power" or below == () { return product(atoms) }
  let above = atoms.filter(a => a not in below)
  let above = if above == () { "1" } else { product(above) }
  let under = product(below, power: a => -a.power)
  if per-mode == "fraction" { return math.frac(above, under) }
  above
  $\/$.body
  if below.len() > 1 { $\(#under\)$.body } else { under }
}

// ----- Quantities -----

#let number-pattern = regex(
  "^([<>=~≤≥]|<=|>=)?([+-])?(\d*)(?:[.,](\d*))?(?:\((\d+)\)|(?:\+-|±)(\d*)(?:[.,](\d*))?)?(?:[eE]([+-]?\d+))?$",
)

// "2.5e6" -> its parts; none when it is not a number.
#let parse-number(number) = {
  let text = if type(number) == str { number } else { str(number) }
  let m = text.replace("\u{2212}", "-").replace(regex("\s"), "").match(number-pattern)
  if m == none { return none }
  let (comparator, sign, int-part, dec, unc, unc-int, unc-dec, exponent) = m.captures
  let text(x) = if x == none { "" } else { x }
  let (int-part, dec, unc) = (int-part, dec, unc).map(text)
  if int-part + dec == "" and exponent == none { return none }
  // 1 +- 0.1 is printed as 1.0(1): as many decimals as the uncertainty has.
  if unc-int != none {
    let unc-dec = text(unc-dec)
    let n = calc.max(dec.len(), unc-dec.len())
    let pad(s) = s + "0" * (n - s.len())
    (dec, unc) = (pad(dec), (unc-int + pad(unc-dec)).trim("0", at: start))
  }
  (
    comparator: text(comparator),
    sign: text(sign),
    int: if int-part == "" { if dec == "" { "1" } else { "0" } } else { int-part },
    dec: dec,
    unc: unc,
    exponent: if exponent == none { 0 } else { int(exponent) },
  )
}

// A mantissa of exactly 1: left out before a power of ten or a unit, but
// not in a number with `keep`.
#let is-unity(n) = {
  n.comparator + n.sign + n.dec + n.unc == "" and n.int == "1" and not n.at("keep", default: false)
}

// What to print for a number and a unit: (number or none, atoms).
//
// prefix-mode, as in siunitx:
//   input             the unit stays as it was written
//   combine-exponent  the power of ten becomes a prefix of the unit
//   extract-exponent  the prefixes become part of the power of ten
#let resolve-quantity(number, atoms, prefix-mode, engineering: false) = {
  if number == none { return (none, atoms) }
  if prefix-mode == "combine-exponent" {
    let folded = fold-exponent(atoms, number.exponent, engineering: engineering)
    if folded != none {
      number.exponent = 0
      return (if is-unity(number) { none } else { number }, folded)
    }
  }
  if prefix-mode != "input" {
    let (bare, exponent) = extract-prefixes(atoms)
    number.exponent = int(number.exponent + exponent)
    atoms = bare
  }
  (if is-unity(number) and number.exponent == 0 { none } else { number }, atoms)
}

#let number-content(n, sep) = {
  if not is-unity(n) or n.exponent == 0 {
    n.comparator
    n.sign.replace("-", "\u{2212}")
    digits(n.int, n.dec, sep: sep, from: 5)
    if n.unc != "" { "(" + n.unc + ")" }
    // Class "normal": as an operator the dot may end a line.
    if n.exponent != 0 { $med class("normal", dot.op) med$.body }
  }
  if n.exponent != 0 { math.attach("10", t: str(n.exponent)) }
}

#let quantity-content(number, atoms, per-mode: "power", sep: ",") = {
  if number != none { number-content(number, sep) }
  if number != none and atoms != () {
    // No space in 5° and 3′.
    if atoms.first().at("symbol", default: "") not in ("°", "′", "″") { thin-space }
  }
  unit-content(atoms, per-mode)
}
