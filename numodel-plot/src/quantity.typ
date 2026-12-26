// \qtyPlain and \pzuIfUnitNonEngTF, for use in running text.

#import "setup.typ": settings
#import "unit.typ": non-engineering, parse-number, parse-unit, quantity-content, resolve-quantity

/// A number with a unit, as siunitx's \qty, except that a mantissa of
/// exactly 1 is left out: qtyPlain("1e3", "m", prefix-mode:
/// "combine-exponent") is just km.  Give the number as a string to keep
/// its power of ten and its zeros; an empty one prints the unit alone.
///
/// prefix-mode: "input", "combine-exponent" or "extract-exponent".
#let qtyPlain(number, unit, prefix-mode: "input") = context {
  let cfg = settings.get().last()
  let parsed = if number not in ("", none) { parse-number(number) }
  assert(parsed != none or number in ("", none), message: "numodel-plot: " + repr(number) + " is not a number")
  assert(prefix-mode in ("input", "combine-exponent", "extract-exponent"), message: "numodel-plot: unknown prefix-mode " + repr(prefix-mode))
  let (n, atoms) = resolve-quantity(parsed, parse-unit(unit), prefix-mode)
  let sep = (comma: ",", point: ".").at(cfg.decimal-separator)
  math.equation(quantity-content(n, atoms, per-mode: cfg.per-mode, sep: sep))
}

/// Whether a unit has a power of ten that is not a multiple of three (cm,
/// dL, hPa).  The axis of such a unit is not scaled.
#let unit-non-engineering(unit) = non-engineering(parse-unit(unit))

/// The same as \pzuIfUnitNonEngTF: one of two values.
#let pzuIfUnitNonEngTF(unit, yes, no) = if unit-non-engineering(unit) { yes } else { no }
