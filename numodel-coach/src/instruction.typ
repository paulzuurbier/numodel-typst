// The instruction of a model as HTML for the instruction window of Coach.
//
// Coach shows the tags that the activities of CMA use: p, b, i, u, sub,
// sup, br, ul, ol and li.  Everything else becomes its text.

#import "../../numodel/src/model.typ": warn
#import "../../numodel/src/latex.typ": text-content, tokens-of
#import "../../numodel/src/plaintext.typ": plain-unit

#let escaped(s) = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\u{a0}", " ")
#let tagged(tag, html) = "<" + tag + ">" + html + "</" + tag + ">"
#let quote-mark = "\u{e000}"
#let after-function = "\u{e001}" // a space, except before a parenthesis

#let no-form(what) = {
  warn("Coach, instruction: ", what, " has no form in Coach and is left out")
  ""
}
#let of-the-document = "a value that the document computes"

// ----- Maths -----

#let relations = "=<>≤≥⩽⩾≠≈∝→⇒∼≡"
#let same-signs = ("⋅": "·", "∗": "*", "⩽": "≤", "⩾": "≥", "-": "\u{2212}", "∶": ":", "′": "'")
#let binary = regex("[+\u{2212}±=<>≤≥≠≈]|&[lg]t;")

#let math-html(c) = {
  if c == none { return "" }
  if type(c) == str { return escaped(c) }
  let kind = repr(c.func())
  let part(key) = math-html(c.at(key, default: none))
  let scripts(tag, ..keys) = {
    let html = keys.pos().map(part).join()
    if html.match(regex("^'+$")) != none { html } else if html != "" { tagged(tag, html) }
  }
  if kind == "text" { escaped(c.text) } else if kind == "symbol" {
    c.text.clusters().map(x => {
      let x = same-signs.at(x, default: x)
      if x.match(regex("^[A-Za-z]$")) != none { tagged("i", x) } else if x in relations { " " + escaped(x) + " " } else { escaped(x) }
    }).join(default: "")
  } else if "children" in c.fields() {
    if kind != "sequence" { return no-form("a " + kind + " in a formula") }
    let out = ""
    // A space is seen only beside a word: 0,50 "kg".
    let is-word(i) = {
      let c = c.children.at(i, default: none)
      i >= 0 and c != none and c.func() == text and c.text.match(regex("^[\d.,]*$")) == none
    }
    for (i, child) in c.children.enumerate() {
      let html = if repr(child.func()) == "space" and (is-word(i - 1) or is-word(i + 1)) { " " } else { math-html(child) }
      // Between two terms a sign has spaces, in -3 it has not.
      if html in ("+", "\u{2212}", "±") and out.match(regex("[^\s(]$")) != none { html = " " + html + " " }
      out += html
    }
    out
  } else if kind == "attach" {
    scripts("sub", "bl")
    scripts("sup", "tl")
    part("base")
    scripts("sub", "b", "br")
    scripts("sup", "t", "tr")
  } else if kind in ("super", "sub") { tagged(if kind == "super" { "sup" } else { "sub" }, part("body")) } else if kind == "primes" { "'" * c.count } else if kind == "frac" {
    let (above, below) = (part("num"), part("denom"))
    // (a + b)/(2m)
    let factors = below.replace(regex("<(sub|sup)>.*?</(sub|sup)>"), "").replace(regex("</?i>"), "").trim()
    if above.contains(binary) { "(" + above + ")" } else { above }
    "/"
    if below.contains(binary) or (factors.clusters().len() > 1 and factors.match(regex("^[\d.,]+$")) == none) { "(" + below + ")" } else { below }
    " " // 1/2 mv, not 1/2mv
  } else if kind == "root" {
    scripts("sup", "index")
    "√(" + part("radicand") + ")"
  } else if kind == "accent" { part("base") + c.accent } else if kind == "op" { part("text") + after-function } else if kind == "h" { " " } else if (
    kind == "linebreak"
  ) { "<br>" } else if kind == "context" { no-form(of-the-document) } else if kind in ("space", "align-point", "metadata", "v") { "" } else {
    part("body") + part("child")
  }
}
#let formula-html(c) = math-html(c).replace("</i><i>", "").replace(after-function + "(", "(").replace(after-function, " ").replace(regex(" +"), " ").trim(" ")

// ----- Text -----

#let styles = (strong: "b", emph: "i", underline: "u", sub: "sub", super: "sup")

// The parts of a text in their order: a string with HTML, (item: "ul" or
// "ol", html) or "\n" for the end of a paragraph.
#let parts-of(c) = {
  if c == none { return () }
  if type(c) == str { return (escaped(c),) }
  let kind = repr(c.func())
  // The parts of an item as one piece of HTML.
  let inline(c) = {
    let html = ""
    let open = none
    for part in parts-of(c) {
      let tag = if type(part) == dictionary { part.item }
      if open != none and tag != open and (tag != none or part.trim() != "") {
        html += "</" + open + ">"
        open = none
      }
      html += if tag != none {
        if open == none { "<" + tag + ">" }
        open = tag
        tagged("li", part.html)
      } else if part == "\n" { if open == none { "\n" } } else { part }
    }
    if open != none { html += "</" + open + ">" }
    html.trim(regex("\s")).replace(regex("\s*\n\s*"), "<br>").replace(
      regex("(?:\\s|<br>)+(</?(?:ul|ol|li)>)"), m => m.captures.first(),
    )
  }
  if kind in ("text", "symbol") { (escaped(c.text),) } else if kind == "space" { (" ",) } else if kind == "smartquote" {
    (if c.at("double", default: true) { quote-mark } else { "’" },)
  } else if kind == "parbreak" { ("\n",) } else if kind == "linebreak" { ("<br>",) } else if kind == "raw" { (escaped(c.text),) } else if (
    kind == "equation"
  ) {
    if c.block { ("\n", formula-html(c.body), "\n") } else { (formula-html(c.body),) }
  } else if kind in styles {
    // Spaces stay outside the tag.
    (tagged(styles.at(kind), inline(c.body)),)
  } else if c.func() == list.item { ((item: "ul", html: inline(c.body)),) } else if c.func() == enum.item { ((item: "ol", html: inline(c.body)),) } else if (
    c.func() == terms.item
  ) { ((item: "ul", html: tagged("b", inline(c.term)) + " " + inline(c.description)),) } else if kind == "heading" {
    ("\n", tagged("b", inline(c.body)), "\n")
  } else if kind == "context" { (no-form(of-the-document),) } else if kind in ("table", "grid", "image", "figure") { (no-form("a " + kind),) } else if (
    "children" in c.fields()
  ) { c.children.map(parts-of).join(default: ()) } else if kind in ("metadata", "h", "v") { (if kind == "h" { " " },).filter(x => x != none) } else {
    parts-of(c.at("body", default: c.at("child", default: none)))
  }
}

// Straight quotes become pairs.
#let paired(html) = html.split(quote-mark).enumerate().map(((i, part)) => if i == 0 { part } else if calc.odd(i) { "“" + part } else { "”" + part }).join()

// (html, text)
#let html-of(body) = {
  let blocks = ()
  let paragraph = ""
  let open = none
  let close(blocks, paragraph) = {
    let html = paragraph.replace(regex("\s+"), " ").trim()
    if html != "" { blocks.push(tagged("p", html)) }
    blocks
  }
  for part in parts-of(body) + ("\n",) {
    if type(part) == dictionary {
      blocks = close(blocks, paragraph)
      paragraph = ""
      let item = tagged("li", part.html)
      if open == part.item { blocks.last() = blocks.last().slice(0, -5) + item + "</" + open + ">" } else { blocks.push(tagged(part.item, item)) }
      open = part.item
    } else if part == "\n" {
      blocks = close(blocks, paragraph)
      paragraph = ""
    } else {
      if part.trim() != "" { open = none }
      paragraph += part
    }
  }
  let html = tagged("body", paired(blocks.join(default: "")))
  let text = html.replace("<li>", "- ").replace(regex("</p>|</li>|<br>"), "\n").replace(regex("<[^>]+>"), "")
  (html: html, text: text.replace("&lt;", "<").replace("&gt;", ">").replace("&amp;", "&").trim("\n", at: end))
}

// A quantity in LaTeX, such as \qty{9.81}{\m\per\s\squared}, as Coach
// writes it: 9,81 m/s<sup>2</sup>.
#let coach-quantity(number, atoms) = {
  if number != none { number.replace(regex("\s"), "").replace(regex("(\d)\.(\d)"), m => m.captures.join(",")) }
  if number != none and atoms != () { " " }
  let unit = plain-unit(atoms).split(regex("\^"))
  for (i, piece) in unit.enumerate() {
    let power = if i > 0 { piece.match(regex("^-?\d+")) }
    if power == none { if i > 0 { "^" } + piece } else {
      super(power.text)
      piece.slice(power.end)
    }
  }
}

// The instruction of a model, (html, text), or none.
#let instruction-of(data) = {
  let item = data.instruction
  if item == none { return none }
  html-of(if "tex" in item { text-content(tokens-of(item.tex), units: item.units, quantity-as: coach-quantity) } else { item.body })
}
