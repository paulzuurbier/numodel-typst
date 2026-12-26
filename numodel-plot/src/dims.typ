// \calcplotdims: round the axis limits to ticks of exactly 1 cm, decide
// where the axes go, and build the axis labels.

#import "number.typ": logb, pow10, sig, to-number
#import "unit.typ": non-engineering, parse-number, parse-unit, quantity-content, resolve-quantity, unit-content
#import "setup.typ": merged, settings

// An axis without range -- a constant series, a single point -- runs
// from 0 to the value; one that is 0 throughout from 0 to 1.
#let widen(lo, hi) = {
  if lo != hi { return (lo, hi) }
  let (lo, hi) = (calc.min(0, lo), calc.max(0, hi))
  (lo, if lo == hi { 1 } else { hi })
}

// Outward to whole ticks; `first` counts the ticks from the origin.
#let snap(lo, hi, distance) = {
  let first = calc.floor(sig(lo / distance))
  let last = calc.ceil(sig(hi / distance))
  (min: sig(first * distance), max: sig(last * distance), first: first, cm: last - first)
}

// The value of 1 cm: 1, 2, 2.5 or 5 times a power of ten, the smallest
// with which the axes, each a (min, max, cmmax), are within their maximum.
#let tick-distance(..axes) = {
  let axes = axes.pos()
  let e = logb(sig(calc.max(..axes.map(((lo, hi, _)) => hi - lo))))
  let candidates = (e - 1, e, e + 1).map(k => (1, 2, 2.5, 5).map(m => sig(m * pow10(k)))).flatten()
  let fits(distance) = axes.all(((lo, hi, cmmax)) => snap(lo, hi, distance).cm <= cmmax)
  let found = candidates.find(fits)
  // Zero in the middle takes 2 cm, also when the maximum is 1.
  if found != none { found } else { candidates.last() }
}

// pgfplots' own rule for an axis whose label does not carry the power of
// ten: split it off above 10^3 and below 10^-1.
#let own-scale(magnitude) = {
  let e = if magnitude > 0 { logb(magnitude) } else { 0 }
  if e > 3 or e < -1 { e } else { 0 }
}

// v (m/s) and its variants.  `inner` is what goes between the brackets.
#let label-content(qty, inner, format) = {
  let qty = if type(qty) == str { eval(qty, mode: "math") } else { qty }
  if format == "qty-only" { $#qty$ }
  else if inner == none { $#qty$ }
  else if format == "unit-only" { $#inner$ }
  else if format == "iso" { $#qty thin \/ thin \(#inner\)$ }
  else if format == "brackets" { $#qty thin \[#inner\]$ }
  else { $#qty thin \(#inner\)$ }
}

// One axis: its label, the power of ten its tick labels are divided by,
// and whether that power has to be shown next to the axis.
#let axis-label(qty, unit, label, magnitude, cfg) = {
  let own = own-scale(magnitude)
  if label != auto or (qty == none and unit == none) {
    return (label: if label != auto { label }, scale: own, show-scale: own != 0)
  }
  let atoms = parse-unit(unit)
  let format = cfg.axis-label-format
  let exponent = if magnitude > 0 { 3 * calc.floor(logb(magnitude) / 3) } else { 0 }
  if exponent == 0 or non-engineering(atoms) {
    let inner = if atoms != () { unit-content(atoms, cfg.per-mode) }
    return (label: label-content(qty, inner, format), scale: own, show-scale: own != 0)
  }
  let mode = (prefix: "combine-exponent", exponent: "extract-exponent", input: "input").at(cfg.scale-format)
  let (number, atoms) = resolve-quantity(
    parse-number("1e" + str(exponent)), atoms, mode, engineering: true,
  )
  let inner = quantity-content(number, atoms, per-mode: cfg.per-mode)
  (
    label: label-content(qty, inner, format),
    scale: exponent,
    // Without the unit the label has no room for the power of ten.
    show-scale: format == "qty-only",
  )
}

#let plot-dims(limits, labels, cfg) = {
  let (xmin, xmax, ymin, ymax) = limits.map(to-number)
  assert(xmin <= xmax, message: "numodel-plot: xmin is larger than xmax")
  assert(ymin <= ymax, message: "numodel-plot: ymin is larger than ymax")
  let (xmin, xmax) = widen(xmin, xmax)
  let (ymin, ymax) = widen(ymin, ymax)
  let (x-axis, y-axis) = ((xmin, xmax, cfg.xcmmax), (ymin, ymax, cfg.ycmmax))
  // One tick is 1 cm on both axes, so equal distances are equal scales.
  let (dx, dy) = if cfg.equal { (tick-distance(x-axis, y-axis),) * 2 }
    else { (tick-distance(x-axis), tick-distance(y-axis)) }
  let x = snap(xmin, xmax, dx)
  let y = snap(ymin, ymax, dy)

  let magnitude(axis) = calc.max(calc.abs(axis.min), calc.abs(axis.max))
  let xl = axis-label(labels.xlabelqty, labels.xlabelunit, labels.xlabel, magnitude(x), cfg)
  let yl = axis-label(labels.ylabelqty, labels.ylabelunit, labels.ylabel, magnitude(y), cfg)

  // Where an axis runs, as seen along the other one: through zero when
  // the data straddles it, else along the edge that is nearest to zero.
  let place(other) = if other.min < 0 and other.max > 0 { "middle" }
    else if other.max <= 0 { "far" }
    else { "near" }
  (
    xmin: x.min, xmax: x.max, ymin: y.min, ymax: y.max,
    xcm: x.cm, ycm: y.cm,
    xtickdistance: dx, ytickdistance: dy,
    xfirst: x.first, yfirst: y.first,
    xaxis: (near: "bottom", middle: "middle", far: "top").at(place(y)),
    yaxis: (near: "left", middle: "middle", far: "right").at(place(x)),
    xlabel: xl.label, ylabel: yl.label,
    xscale: xl.scale, yscale: yl.scale,
    show-xscale: xl.show-scale, show-yscale: yl.show-scale,
  )
}

/// The dimensions of a plot without drawing it; needs context.  Takes the
/// limits, the labels and the keys of numodelplotsetup, and returns a
/// dictionary with xmin ... ymax (rounded), xcm, ycm, xtickdistance,
/// ytickdistance, xlabel, ylabel, xscale, yscale, xaxis and yaxis.
#let calcplotdims(
  xmin: 0, xmax: 0, ymin: 0, ymax: 0,
  xlabelqty: none, xlabelunit: none, xlabel: auto,
  ylabelqty: none, ylabelunit: none, ylabel: auto,
  ..keys,
) = plot-dims(
  (xmin, xmax, ymin, ymax),
  (
    xlabelqty: xlabelqty, xlabelunit: xlabelunit, xlabel: xlabel,
    ylabelqty: ylabelqty, ylabelunit: ylabelunit, ylabel: ylabel,
  ),
  merged(settings.get().last(), keys.named()),
)
