// Values as they are printed: rounded to significant figures or decimals,
// as siunitx does it, on the decimal digits (2.25 becomes 2.3).

#import "../../numodel-plot/src/number.typ": ascii
#import "../../numodel-plot/src/unit.typ": extract-prefixes, fold-exponent, parse-number, quantity-content

// Digits rounded to n of them: d1.d2d3... times 10^exponent, with zeros
// added when there are fewer.  None left (n <= 0): 0, or 1 when the first
// digit rounds up.
#let round-digits(number, n) = {
  let d = number.digits
  if n < 0 { return number + (digits: "", exponent: number.exponent - n) }
  if d.len() <= n { return number + (digits: d + "0" * (n - d.len())) }
  let up = int(d.at(n)) >= 5
  let kept = d.slice(0, n)
  if up {
    let nines = kept.len() - kept.trim("9", at: end).len()
    let head = kept.slice(0, n - nines)
    if head == "" { return number + (digits: "1" + "0" * n, exponent: number.exponent + 1, carried: true) }
    kept = head.slice(0, -1) + str(int(head.last()) + 1) + "0" * nines
  }
  number + (digits: kept)
}

// A number as its decimal digits.  Twelve of them, so that binary noise
// (162.6000000000094) does not show.
#let decimal(x) = {
  let text = ascii(calc.abs(x))
  let whole = text.split(".").first()
  let all = text.replace(".", "")
  let bare = all.trim("0", at: start)
  if bare == "" { return (negative: false, digits: "0", exponent: 0, zero: true) }
  let number = (
    negative: x < 0,
    digits: bare.trim("0", at: end),
    exponent: whole.len() - 1 - (all.len() - bare.len()),
    zero: false,
  )
  if number.digits.len() > 12 {
    number = round-digits(number, 12)
    number.digits = number.digits.trim("0", at: end)
  }
  number
}

// The value itself without binary noise.
#let clean(x) = if x != x or calc.abs(x) == float.inf or x == 0 { x } else {
  let (negative, digits, exponent) = decimal(x)
  float((if negative { "-" }) + digits.first() + "." + digits.slice(1) + "0e" + ascii(exponent))
}

// The parts of a printed number, as parse-number gives them.
#let parts(negative, int, dec, exponent) = (
  comparator: "", sign: if negative { "-" } else { "" }, int: int, dec: dec, unc: "", exponent: exponent, keep: true,
)
// d1.d2d3... times 10^exponent, with the decimal point after digit
// `exponent - power + 1`, so times 10^power.
#let placed(number, power) = {
  let d = number.digits
  let point = number.exponent - power + 1
  if point <= 0 { parts(number.negative, "0", "0" * -point + d, power) } else if (
    d.len() <= point
  ) { parts(number.negative, d + "0" * (point - d.len()), "", power) } else {
    parts(number.negative, d.slice(0, point), d.slice(point), power)
  }
}

// Exactly n digits: 99.6 to two is 1.0 10^2, one digit fewer than the
// carry leaves.
#let significant(number, n) = {
  let number = round-digits(number, n)
  number + (digits: number.digits.slice(0, n))
}

// To `figures` significant figures.  Below 0.01 and from 10^figures on,
// where zeros would hide how many are significant, with a power of ten:
// 293 to two figures is 2.9 10^2.
#let to-figures(x, figures) = {
  let number = decimal(x)
  if number.zero { return parts(false, "0", "", 0) }
  let number = significant(number, figures)
  placed(number, if number.exponent > -3 and number.exponent < figures { 0 } else { number.exponent })
}
// To `places` decimals, never with a power of ten.
#let to-places(x, places) = {
  let number = decimal(x)
  if number.zero { return parts(false, "0", "0" * places, 0) }
  let rounded = round-digits(number, number.exponent + 1 + places)
  if rounded.digits.trim("0") == "" { return parts(false, "0", "0" * places, 0) }
  placed(rounded, 0)
}

// `digits` is a number of significant figures, or (decimals: n).
#let rounded(x, digits) = {
  if type(digits) == dictionary { to-places(x, digits.decimals) } else { to-figures(x, digits) }
}

// With an engineering prefix, 1500 W as 1.5 kW: (number, atoms).  Where no
// prefix fits (3000 m^2, or no unit at all) the power of ten stays.
#let prefixed(x, atoms, digits) = {
  let number = decimal(x)
  if number.zero or atoms == () { return (rounded(x, digits), atoms) }
  // 0.025 m^3 is 25 dm^3, but 5000 cm is 50 m rather than 5 dam.
  let engineering-only = calc.abs(atoms.first().at("power", default: 1)) == 1
  // First without the prefixes the unit has, so that 0.05 cm is 500 um.
  let engineering(e) = 3 * calc.floor(e / 3)
  let (bare, shift) = extract-prefixes(atoms)
  // Rounded, 999.9 m may be 1.00 km.
  let mantissa(power) = {
    if type(digits) == dictionary {
      placed(round-digits(number, number.exponent + 1 - power + digits.decimals), power)
    } else { placed(significant(number, digits), power) }
  }
  let attempt(atoms, shift) = {
    let power = engineering(number.exponent + shift)
    let result = mantissa(power - shift)
    if result.int.len() > 3 {
      power += 3
      result = mantissa(power - shift)
    }
    let folded = if power == 0 { atoms } else { fold-exponent(atoms, power, engineering: engineering-only) }
    if folded != none { (result + (exponent: 0), folded) }
  }
  let result = attempt(atoms, 0)
  if result == none { result = attempt(bare, int(shift)) }
  if result == none { (rounded(x, digits), atoms) } else { result }
}

// What the user typed, "0.240" or 1.5e-3, with nothing rounded.
#let as-typed(start) = parse-number(ascii(start)) + (keep: true)

// Content for a number that may have a unit.
#let shown(number, atoms, per-mode: "power", sep: ",") = {
  math.equation(quantity-content(number, atoms, per-mode: per-mode, sep: sep))
}
#let shown-value(x, digits, atoms, per-mode: "power", sep: ",") = {
  // A model that ran away.
  if x != x { return math.equation("NaN") }
  if calc.abs(x) == float.inf { return if x < 0 { $-infinity$ } else { $infinity$ } }
  shown(rounded(x, digits), atoms, per-mode: per-mode, sep: sep)
}
