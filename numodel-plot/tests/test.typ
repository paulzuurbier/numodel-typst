// Regression tests.  They pass when this file compiles:
//   typst compile --root .. test.typ      (in the folder tests)
//
// The sections follow the LaTeX package's testfiles, p001 ... p007, and
// the expected values are those of its .tlg files.

#import "../lib.typ": *
#import "../src/unit.typ": *
#import "../src/number.typ": logb, pow10, sig, tick-number, to-number
#import "../src/elements.typ": clip-runs, restrict, sample
#import "../src/setup.typ": defaults, merged

#let equal(got, expected, ..about) = assert.eq(
  got, expected, message: about.pos().map(repr).join(" ") + ": " + repr(got) + " instead of " + repr(expected),
)

// Units and quantities as plain text, as the .tlg files record them.
#let sign(x) = str(x).replace("\u{2212}", "-")
#let unit-text(atoms) = atoms.map(a => {
  prefix-symbols.at(prefix-key(a.prefix)) + a.symbol + if a.power != 1 { "^" + sign(a.power) }
}).join(" ", default: "")
#let number-text(n) = if n == none { "" } else {
  let mantissa = n.comparator + n.sign + n.int + if n.dec != "" { "." + n.dec } + if n.unc != "" { "(" + n.unc + ")" }
  let power = if n.exponent != 0 { "10^" + sign(n.exponent) }
  if power == none { mantissa } else if mantissa == "1" { power } else { mantissa + "x" + power }
}
#let plain(number, unit, mode, ..more) = {
  let (n, atoms) = resolve-quantity(parse-number(number), parse-unit(unit), mode, ..more)
  (number-text(n), unit-text(atoms)).filter(s => s != "").join(" ", default: "")
}

= p001: rounding to whole ticks

#context {
  let d = calcplotdims(xmin: 0, xmax: 9.7, ymin: 0, ymax: 4.85)
  equal((d.xmin, d.xmax, d.xtickdistance, d.xcm), (0, 10, 1, 10))
  equal((d.ymin, d.ymax, d.ytickdistance, d.ycm), (0, 5, 0.5, 10))
  let d = calcplotdims(xmin: -10, xmax: 10, ymin: -3, ymax: 3, equal: true)
  equal((d.xmin, d.xmax, d.xtickdistance, d.xcm), (-10, 10, 2, 10))
  equal((d.ymin, d.ymax, d.ytickdistance, d.ycm), (-4, 4, 2, 4))

  // Decimal limits that binary fractions only come close to.
  for k in range(1, 100) {
    let x = k / 10
    let d = calcplotdims(xmax: x, ymax: 3 * 0.1)
    equal(calc.rem(d.xcm, 1), 0)
    equal(d.xmax >= x and d.xmax - x < d.xtickdistance, true, x)
    equal((d.ymax, d.ycm), (0.3, 6))
  }
  // A maximum is a maximum, also after rounding outward.
  let d = calcplotdims(xmax: 9, xcmmax: 4, ymin: 0.5, ymax: 10.4)
  equal((d.xtickdistance, d.xcm, d.ytickdistance, d.ycm), (2.5, 4, 2, 6))
  let d = calcplotdims(xmin: 2, xmax: 8, ymax: 7, xcmmax: 3, ycmmax: 3, equal: true)
  equal((d.xtickdistance, d.xcm, d.ycm), (5, 2, 2))
  // The same picture at every order of magnitude.
  for e in range(-30, 31) {
    let d = calcplotdims(xmin: -3 * pow10(e), xmax: 7 * pow10(e), ymax: 1)
    equal((d.xcm, d.xfirst, d.xtickdistance), (10, -3, sig(pow10(e))), e)
  }
}

= p002: drawing

#drawplot(
  xmin: 0, xmax: 10, ymin: 0, ymax: 5,
  xlabelqty: $t$, xlabelunit: "s", ylabelqty: $v$, ylabelunit: "m/s",
  addplot(x => 0.5 * x),
)

// Every element and every kind of data in one plot.
#drawplot(xmin: -2, xmax: 4, ymin: "-1,5", ymax: "3e0", ticks: (minor: 1), {
  addplot(x => if calc.abs(x) < 0.1 { none } else { 1 / x }, name: "hyperbola")
  addlegendentry($1 \/ x$)
  addplot(t => (calc.cos(t), calc.sin(t)), domain: (0, 2 * calc.pi), color: red)
  addplot((("0", "0,5"), ("1", "1.5"), ("3", "2")), smooth: true, mark: "o", legend: [points])
  addplot(range(4), (0, 1, 0, 1), only-marks: true, mark: "square*", mark-repeat: 2)
  fillbetween("hyperbola", 0, domain: (1, 2), legend: [area])
  addnode((2, 2), [text], anchor: "south west", halo: true)
  addoverlay(d => place(line(start: (d.point)(0, 0), end: (d.point)(1, 1))))
})

= p003: a mantissa of 1

#let modes = ("extract-exponent", "combine-exponent", "input")
#let case(number, unit, ..expected) = for (mode, text) in modes.zip(expected.pos()) {
  equal(plain(number, unit, mode), text, number, unit, mode)
}
#case("1e-3", `\km`, "m", "m", "10^-3 km")
#case("1", `\metre\per\second`, "m s^-1", "m s^-1", "m s^-1")
#case("1e3", `\metre`, "10^3 m", "km", "10^3 m")
#case("1", `\hertz`, "Hz", "Hz", "Hz")
#case("1e-3", `\kilo\metre\per\second`, "m s^-1", "m s^-1", "10^-3 km s^-1")
#case("2.5e6", `\gram`, "2.5x10^3 kg", "2.5 Mg", "2.5x10^6 g")
#case("4.2", `\kilo\metre`, "4.2x10^3 m", "4.2 km", "4.2 km")
#case("10", `\metre`, "10 m", "10 m", "10 m")
#case("1.0", `\metre`, "1.0 m", "1.0 m", "1.0 m")
#case("1e-6", `\metre`, "10^-6 m", "μm", "10^-6 m")
#case("-1", `\metre`, "-1 m")
#case("<1", `\metre`, "<1 m")
#case("1(1)", `\metre`, "1(1) m")
#case("1+-0.1", `\metre`, "1.0(1) m")
#equal(unit-text(parse-unit(`\metre`)), "m")
#qtyPlain("", "m"), #qtyPlain("1e3", "m"), #qtyPlain("1e3", "m", prefix-mode: "combine-exponent"),
#qtyPlain("-12345.6789", "m/s"), #qtyPlain("2.5(1)e-3", "kg"), #qtyPlain(500, "W"), #qtyPlain("30", "°")

// A quantity is never split at the dot, however narrow the column.
#context for (number, unit) in (("4.41e-19", "J"), ("1e5", "Pa"), ("12345.6", "m/s^2")) {
  let body = math.equation(quantity-content(parse-number(number) + (keep: true), parse-unit(unit)))
  equal(measure(body, width: 1mm).height, measure(body).height, number, unit)
}

= p004: units with their own order of magnitude

#for unit in (
  `\metre`, `\kilo\metre`, `\milli\metre`, `\micro\metre`, `\gram`, `\kilogram`, `\metre\per\second`,
  `\newton\metre`, `\percent`, `\kilo\metre\squared`, `\milli\metre\cubed`, `\centi\metre\cubed`,
  `\centi\metre\per\centi\second`, "cm^3", "cm/cs", "Nm", "kWh", "rpm", "", none,
) { equal(unit-non-engineering(unit), false, unit) }
#for unit in (
  `\centi\metre`, `\deci\litre`, `\deca\metre`, `\hecto\pascal`, `\cm`, `\dm`, `\hL`,
  `\square\centi\metre`, `\centi\metre\squared`, "cm", "dL", "dam", "hPa", "cm^2", "cm²", "N/cm^2", "dB",
) { equal(unit-non-engineering(unit), true, unit) }
#equal(pzuIfUnitNonEngTF("cm", 1, 2), 1)

= p005: axis labels

// The power of ten of an axis up to `max`, and its label.
#let axis(unit, max, format) = {
  let atoms = parse-unit(unit)
  let e = 3 * calc.floor(logb(max) / 3)
  if e == 0 or non-engineering(atoms) { return unit-text(atoms) }
  let mode = (prefix: "combine-exponent", exponent: "extract-exponent", input: "input").at(format)
  plain("1e" + str(e), unit, mode, engineering: true)
}
#for (unit, max, format, expected) in (
  (`\second`, 5000, "prefix", "ks"),
  (`\metre\per\second`, 5e6, "prefix", "Mm s^-1"),
  (`\joule`, 3e-6, "prefix", "μJ"),
  (`\metre\per\second\squared`, 4000, "prefix", "km s^-2"),
  (`\metre\squared`, 4e6, "prefix", "km^2"),
  (`\metre\cubed`, 4e3, "prefix", "10^3 m^3"),
  (`\second`, 5000, "exponent", "10^3 s"),
  (`\metre\per\second`, 5e6, "exponent", "10^6 m s^-1"),
  (`\joule`, 3e-6, "exponent", "10^-6 J"),
  (`\mega\joule\per\kilo\gram`, 5e7, "prefix", "TJ kg^-1"),
  (`\mega\joule\per\kilo\gram`, 5e7, "exponent", "10^12 J kg^-1"),
  (`\mega\joule\per\kilo\gram`, 5e7, "input", "10^6 MJ kg^-1"),
  (`\kilo\metre`, 5000, "input", "10^3 km"),
  (`\second`, 5000, "input", "10^3 s"),
  (`\gram`, 2e6, "prefix", "Mg"),
  (`\gram`, 2e6, "exponent", "10^3 kg"),
  (`\gram`, 2e6, "input", "10^6 g"),
  (`\centi\metre`, 5000, "prefix", "cm"),
  (`\hecto\pascal`, 5000, "prefix", "hPa"),
  (`\centi\metre\per\centi\second`, 5000, "prefix", "10^3 m s^-1"),
  (`\centi\metre\cubed`, 5000, "prefix", "10^-3 m^3"),
  (`\metre`, 5, "prefix", "m"),
  ("", 5, "prefix", ""),
  ("", 5000, "prefix", "10^3"),
  // Not in the LaTeX tests.
  ("1/s", 5000, "prefix", "ms^-1"),
  ("Nm", 5000, "prefix", "kN m"),
  ("h", 5000, "prefix", "10^3 h"), // not kh
  ("rpm", 5000, "prefix", "10^3 rpm"),
) { equal(axis(unit, max, format), expected, unit, max, format) }

// Ways to write the same unit.
#for (a, b) in (
  ("m/s^2", `\m\per\s\squared`), ("m/s²", "m s^-2"), ("m s⁻²", "metre per second squared"),
  ("MJ/kg", `\mega\joule\per\kilo\gram`), ("J/(kg K)", `\J\per\kg\per\K`), ("J/kg/K", "J kg^{-1} K^{-1}"),
  ("um", "μm"), ("\u{b5}m", `\micro\metre`), ("kohm", "kΩ"), ("m^4", `\metre\tothe{4}`), ("m3", `\cubic\metre`),
  ("W/m^2", "W·m^-2"), ("kg*m/s", "kg m/s"), ("l", `\litre`), ("%", `\%`), ("degC", `\degreeCelsius`),
  ("min", `\minute`), ("Pa", `\pascal`), ("cd", `\candela`), ("mmol/L", `\milli\mole\per\litre`),
) { equal(parse-unit(a), parse-unit(b), a, b) }
#equal(parse-unit("m/s"), parse-unit("\m\per\s"))
#equal(unit-text(parse-unit("kWh")), "kW h")
#equal(parse-unit("kWh").map(a => a.joined), (false, true))

= p007: awkward ranges

#context {
  let d = calcplotdims(xmax: 1000000, ymax: 1000000000, xlabelqty: $s$, xlabelunit: "m", ylabelqty: $E$, ylabelunit: "J")
  equal((d.xmin, d.xmax, d.xtickdistance, d.xscale), (0, 1000000, 100000, 6))
  equal((d.ymin, d.ymax, d.ytickdistance, d.yscale), (0, 1000000000, 100000000, 9))
  let d = calcplotdims(xmax: 5, ymin: 3, ymax: 3)
  equal((d.ymin, d.ymax, d.ytickdistance), (0, 3, 0.5))
  let d = calcplotdims(xmax: 5, ymin: -0.2, ymax: -0.2)
  equal((d.ymin, d.ymax, d.ytickdistance), (-0.2, 0, 0.02))
  let d = calcplotdims()
  equal((d.xmin, d.xmax, d.ymin, d.ymax), (0, 1, 0, 1))
}

= Axis placement and scaling

#context {
  // The nine combinations of the quadrants example.
  for (limits, expected) in (
    ((0, 10, 0, 5), ("bottom", "left")),
    ((-10, 0, 0, 5), ("bottom", "right")),
    ((-10, 0, -5, 0), ("top", "right")),
    ((0, 10, -5, 0), ("top", "left")),
    ((-5, 10, 0, 5), ("bottom", "middle")),
    ((-10, 0, -3, 3), ("middle", "right")),
    ((-5, 10, -5, 0), ("top", "middle")),
    ((0, 10, -3, 3), ("middle", "left")),
    ((-5, 10, -3, 5), ("middle", "middle")),
  ) {
    let (xmin, xmax, ymin, ymax) = limits
    let d = calcplotdims(xmin: xmin, xmax: xmax, ymin: ymin, ymax: ymax)
    equal((d.xaxis, d.yaxis), expected, limits)
  }
  // Without a unit to carry it, pgfplots' rule: above 10^3 and below 10^-1.
  for (max, scale) in ((5000, 0), (50000, 4), (0.1, 0), (0.05, -2)) {
    let d = calcplotdims(xmax: max, ymax: 1, xlabel: [x])
    equal((d.xscale, d.show-xscale), (scale, scale != 0), max)
  }
  let d = calcplotdims(xmax: 50000, ymax: 1, xlabelqty: $t$, xlabelunit: "s", axis-label-format: "qty-only")
  equal((d.xscale, d.show-xscale), (3, true))
}

= Settings

#numodelplotsetup(xcmmax: 6cm)
#context equal(calcplotdims(xmax: 10, ymax: 1).xcm, 5)
#numodelplotsetup(xcmmax: 3)[#context equal(calcplotdims(xmax: 10, ymax: 1).xcm, 2)]
#context equal(calcplotdims(xmax: 10, ymax: 1).xcm, 5)
#context equal(numodelhalo(), white)
#numodelplotsetup(halo-color: yellow)[#context equal(numodelhalo(), yellow)]
#[
  #show: match-backgrounds
  #block(fill: aqua, inset: 3pt)[
    #context equal(numodelhalo(), aqua)
    #box(fill: lime)[#context equal(numodelhalo(), lime)]
    #block(stroke: red)[#context equal(numodelhalo(), aqua)]
  ]
  #context equal(numodelhalo(), white)
]
#numodelplotsetup(..defaults)

// Part of a style changes only that part, and part of a stroke too.
#{
  let cfg = merged(merged(defaults, (ticks: (minor: 4))), (ticks: (stroke: red), axis: none, xcmmax: 8cm))
  equal((cfg.ticks.minor, cfg.ticks.length, cfg.axis.stroke, cfg.xcmmax), (4, 1.5mm, none, 8))
  equal((cfg.ticks.stroke.paint, cfg.ticks.stroke.thickness), (red, 0.2pt))
  let axis = merged(cfg, (axis: 1pt)).axis
  equal((axis.stroke.paint, axis.stroke.thickness, axis.tip), (auto, 1pt, false))
}

// A unit of one's own, given as content, is printed as it is.
#equal(unit-content(parse-unit([km/h]), "power"), [km/h])
#equal(resolve-quantity(parse-number("2e3"), parse-unit([km/h]), "combine-exponent").first().exponent, 3)
// A name is one word: "meters" is not a metre and a second.
#equal(("meters", "meter", "kWh", "Nm", "mbar").map(unit => parse-unit(unit).map(atom => atom.symbol)), (("meters",), ("m",), ("W", "h"), ("N", "m"), ("bar",)))

= Geometry

// In at the left, out at the top, back in, and out at the bottom.
#equal(
  clip-runs(((-1, 0.5), (0.5, 0.5), (0.5, 2), (0.75, 2), (0.75, -1)), 0, 0, 1, 1),
  (((0, 0.5), (0.5, 0.5), (0.5, 1)), ((0.75, 1), (0.75, 0))),
)
#equal(clip-runs(((0, 0), none, (1, 1), (2, 2)), 0, 0, 3, 3), (((1, 1), (2, 2)),))
#equal(clip-runs(((-1, -1), (-1, 2)), 0, 0, 1, 1), ())
#equal(restrict(((0, 0), (1, 1), (2, 4)), 0.5, 1.5), ((0.5, 0.5), (1, 1), (1.5, 2.5)))
#equal(sample(x => if x == 1 { none } else { 1 / (x - 1) }, (0, 2), 3), ((0, -1), none, (2, 1)))
#equal(("2,5", " 1e3", "\u{2212}4", 7).map(to-number), (2.5, 1000, -4, 7))
#equal(sig(0.1 + 0.2), 0.3)
#equal((logb(1000), logb(999.9), logb(1e-5), logb(1e9)), (3, 2, -5, 9))
#tick-number(-0.30000000000000004), #tick-number(12500), #tick-number(1e6), #tick-number(2.5e-6)

All tests passed.
