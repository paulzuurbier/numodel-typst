// The file format of CMA Coach 7 (.cma7 and .cmr7).
//
// CMA has not documented it; this is what files saved by Coach 7.0 show:
//   - 16 bytes that begin with "CMA ", then records, without checksums;
//   - a container: u64 length of the whole record, 0e 00 00 00 00, u8
//     length of the name, the name, records;
//   - a field: u32 length of the whole record, u32 0x0b, u8 length of the
//     name, u8 flag, u8 type, the name, the value;
//   - types: 0 byte, 2 int32, 3 80-bit extended, 4 cp1252 text, 6 UTF-16
//     text.  Every text is there twice, as `name` and as `name_uuuu`.  A
//     long text has no name, flag 1 and four zero bytes before it.

#let little(x, size) = x.to-bytes(endian: "little", size: size)

// ----- Texts and numbers -----

#let ascii-or-not = regex("[\u{0}-\u{7f}]+|[^\u{0}-\u{7f}]+")

#let utf16(s) = s.matches(ascii-or-not).map(m => {
  let run = m.text
  // A zero after every character.
  if run.first() <= "\u{7f}" { return bytes(run.codepoints().join("\u{0}") + "\u{0}") }
  run.codepoints().map(c => {
    let c = str.to-unicode(c)
    if c < 0x10000 { return little(c, 2) }
    let c = c - 0x10000
    little(0xd800 + c.bit-rshift(10), 2) + little(0xdc00 + c.bit-and(0x3ff), 2)
  }).join()
}).join(default: bytes(()))

#let cp1252-names = (
  "€": 0x80, "‚": 0x82, "ƒ": 0x83, "„": 0x84, "…": 0x85, "†": 0x86, "‡": 0x87, "ˆ": 0x88, "‰": 0x89, "Š": 0x8a,
  "‹": 0x8b, "Œ": 0x8c, "Ž": 0x8e, "‘": 0x91, "’": 0x92, "“": 0x93, "”": 0x94, "•": 0x95, "–": 0x96, "—": 0x97,
  "˜": 0x98, "™": 0x99, "š": 0x9a, "›": 0x9b, "œ": 0x9c, "ž": 0x9e, "Ÿ": 0x9f,
)
// "?" for what it has no character for, as Coach does: Δt -> ?t.
#let cp1252(s) = s.matches(ascii-or-not).map(m => {
  let run = m.text
  if run.first() <= "\u{7f}" { return bytes(run) }
  bytes(run.codepoints().map(c => {
    let code = str.to-unicode(c)
    if code >= 0xa0 and code <= 0xff { code } else { cp1252-names.at(c, default: 0x3f) }
  }))
}).join(default: bytes(()))

// The 80-bit number of an x87: 64 bits of mantissa, the first of which is
// written out, then the exponent with the sign.
#let extended(x) = {
  let x = float(x)
  if x == 0 { return bytes((0,) * 10) }
  // 1 sign bit, 11 bits of exponent, 52 bits of mantissa.
  let bits = int.from-bytes(calc.abs(x).to-bytes(endian: "little"), endian: "little")
  let mantissa = bits.bit-and(0xfffffffffffff) + 0x10000000000000
  let exponent = bits.bit-rshift(52) - 1023 + 16383
  little(mantissa.bit-and(0x1fffff) * 2048, 4) + little(mantissa.bit-rshift(21), 4) + little(exponent + if x < 0 { 0x8000 } else { 0 }, 2)
}

// ----- Records -----

// The records in a piece of a file: (name, leaf, head, value), with the
// bytes between the length and the value in `head`.
#let records(data) = {
  let i = 0
  while i < data.len() {
    let leaf = int.from-bytes(data.slice(i + 4, i + 8), endian: "little") == 0x0b
    let length = int.from-bytes(data.slice(i, i + if leaf { 4 } else { 8 }), endian: "little")
    let (head, name) = if leaf { (i + 4, i + 11) } else { (i + 8, i + 14) }
    let value = name + data.at(if leaf { i + 8 } else { i + 13 })
    ((name: str(data.slice(name, value)), leaf: leaf, head: data.slice(head, value), value: data.slice(value, i + length)),)
    i += length
  }
}
#let written(records) = records.map(((name, leaf, head, value)) => {
  let size = if leaf { 4 } else { 8 }
  little(size + head.len() + value.len(), size) + head + value
}).join(default: bytes(()))

#let field(name, type, value, flag: 0) = (
  name: name, leaf: true, head: bytes((0x0b, 0, 0, 0, name.len(), flag, type)) + bytes(name), value: value,
)
#let int-field(name, x) = field(name, 2, little(x, 4))
#let byte-field(name, x) = field(name, 0, bytes((x,)))
#let number-field(name, x) = field(name, 3, extended(x))
#let text-fields(name, s) = (field(name, 4, cp1252(s)), field(name + "_uuuu", 6, utf16(s)))
#let long-text(s) = {
  let zeros = bytes((0, 0, 0, 0))
  written((field("", 4, zeros + cp1252(s), flag: 1), field("_uuuu", 6, zeros + utf16(s), flag: 1)))
}

// Records with other values: `changes` is name -> the new value, or a
// function that makes it from the old one.
#let changed(data, changes) = {
  let list = records(data)
  for name in changes.keys() {
    assert(list.any(r => r.name == name), message: "numodel-coach: empty.cma7 has no record " + repr(name))
  }
  written(list.map(r => {
    let change = changes.at(r.name, default: r.value)
    r + (value: if type(change) == function { change(r.value) } else { change })
  }))
}
#let changed-file(data, changes) = data.slice(0, 16) + changed(data.slice(16), changes)
