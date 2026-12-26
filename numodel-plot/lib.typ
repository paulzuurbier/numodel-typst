// numodel-plot for Typst: plots on a grid of whole centimetres, after the
// LaTeX package of the same name.
//
// This work may be distributed and/or modified under the conditions of the
// LaTeX Project Public License, version 1.3c or later:
// https://www.latex-project.org/lppl.txt

#import "src/setup.typ": match-backgrounds, numodelhalo, numodelplotsetup
#import "src/dims.typ": calcplotdims
#import "src/elements.typ": addlegendentry, addnode, addoverlay, addplot, fillbetween
#import "src/drawplot.typ": drawplot, mm-dots
#import "src/quantity.typ": pzuIfUnitNonEngTF, qtyPlain, unit-non-engineering
