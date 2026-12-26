// Numbers: decimal exponents, rounding that hides binary noise, and the
// digits of tick labels and quantities.

// str() writes a negative number with U+2212, float() wants a hyphen.
#let ascii(x) = str(x).replace("\u{2212}", "-")

// An axis limit or a coordinate; as a string also with a decimal comma,
// as in many csv files.
#let to-number(x) = float(if type(x) == str { ascii(x.trim()).replace(",", ".") } else { x })

// 10^e, correctly rounded; calc.pow(10.0, e) need not be.
#let pow10(e) = float("1e" + ascii(e))

// Decimal exponent of x > 0, as \fpeval{logb(x)}.  The logarithm alone
// can land just below an integer when x is a power of ten.
#let logb(x) = {
  let e = calc.floor(calc.log(x, base: 10))
  if pow10(e + 1) <= x { e + 1 } else if pow10(e) > x { e - 1 } else { e }
}

// x to 13 significant digits.  Axis limits are decimal numbers, but in
// binary 0.7 / 0.1 falls just short of 7, and 3 * 0.1 prints as
// 0.30000000000000004.  \fpeval calculates in decimal and never sees this.
// Reading the digits back gives the number nearest to that decimal.
#let sig(x) = if x == 0 { 0.0 } else {
  let e = logb(calc.abs(x))
  float(ascii(calc.round(x / pow10(e), digits: 12)) + "e" + ascii(e))
}

#let thin-space = h(1em / 6)

// "12345" -> ("12", "345"); with `left` counted from the left, as in decimals.
#let groups(digits, from, left: false) = {
  let n = digits.len()
  if n < from { return (digits,) }
  let first = if left { 0 } else { calc.rem(n, 3) }
  let parts = if first > 0 { (digits.slice(0, first),) } else { () }
  parts + range(first, n, step: 3).map(i => digits.slice(i, calc.min(i + 3, n)))
}

// Digits as maths, in groups of three from `from` digits on.
#let digits(int, dec, sep: ",", from: 4) = {
  groups(int, from).join(thin-space)
  if dec != "" {
    sep
    groups(dec, calc.max(from, 5), left: true).join(thin-space)
  }
}

// A tick label: no trailing zeros, thin space in the thousands.
#let tick-number(x, sep: ",") = {
  let x = sig(x)
  let parts = str(calc.abs(x)).split(".")
  math.equation({
    if x < 0 { "\u{2212}" }
    digits(parts.first(), parts.at(1, default: ""), sep: sep)
  })
}
