// numodel for Typst: numerical models in a document -- as text, as a
// Forrester diagram, and computed -- after the LaTeX package of the same
// name.
//
// This work may be distributed and/or modified under the conditions of the
// LaTeX Project Public License, version 1.3c or later:
// https://www.latex-project.org/lppl.txt

#import "src/setup.typ": numodelsetup
#import "src/model.typ": modelinstruction, mremoverule, mrule, mruletext, mstop, mvar
#import "src/value.typ": copymodel, mcoords, mnum, modelinstructiontext, mpre, mqty, mstep, mstepat, mvars, newmodel
#import "src/latex.typ": readmodel
#import "src/export.typ": exportmodel
#import "src/plaintext.typ": plaintext
#import "src/textmodel.typ": textmodel
#import "src/graphicmodel.typ": graphicmodel
#import "src/diagrammodel.typ": diagrammodel, tablemodel
#import "../numodel-plot/lib.typ": *
