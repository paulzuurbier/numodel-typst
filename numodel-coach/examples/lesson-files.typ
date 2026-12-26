// The lesson, and the models as files of their own next to it.  A bundle
// needs Typst 0.15 and is still experimental there:
//   typst compile --root . --features bundle --format bundle numodel-coach/examples/lesson-files.typ lesson

#import "../../numodel/lib.typ": exportmodel
#import "../lib.typ": coachfile
#import "lesson.typ": ball

#document("les.pdf")[#include "lesson.typ"]
#asset("coach/vallen.cma7", coachfile(ball))
#asset("coach/vallen-antwoord.cma7", coachfile(ball, blanks: "filled"))
#asset("coach/vallen-grafisch.cma7", coachfile(ball, mode: "graphic"))
#asset("vallen.tex", exportmodel(ball, name: "bal"))
