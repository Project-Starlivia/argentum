// Looks for texts that `parse` is slow on. Each case is a text made to a
// size; it is read at a small size and at one sixteen times as large. A case
// stands out when a unit takes long, or longer in the large text.

///|
/// `piece`, again and again, up to about `size` units.
fn rep(piece : String, size : Int32) -> String {
  let out = StringBuilder()
  let count = size / piece.length() + 1
  for _ in 0..<count {
    out.write_string(piece)
  }
  out.to_string()
}

///|
/// One line: `head`, then `piece` again and again, then `tail`.
fn one(head : String, piece : String, tail : String, size : Int32) -> String {
  head + rep(piece, size) + tail
}

///|
/// Lines of `head piece piece … tail`, each about `width` units.
fn rows(
  head : String,
  piece : String,
  tail : String,
  width : Int32,
  size : Int32,
) -> String {
  rep(one(head, piece, tail, width) + "\n", size)
}

///|
/// `open`, `depth` times, then `inside`, then `close`, `depth` times.
fn wrap(
  open : String,
  inside : String,
  close : String,
  depth : Int32,
) -> String {
  open.repeat(depth) + inside + close.repeat(depth)
}

///|
/// A chain of `name:` lines, each one tab deeper, `depth` deep, with a leaf.
fn chain(depth : Int32) -> String {
  let out = StringBuilder()
  for d in 0..<depth {
    out.write_string("\t".repeat(d))
    out.write_string("a:\n")
  }
  out.write_string("\t".repeat(depth))
  out.write_string("leaf: 1\n")
  out.to_string()
}

///|
/// Lines that go one tab deeper each, `depth` deep, each with a value.
fn stairs(depth : Int32) -> String {
  let out = StringBuilder()
  for d in 0..<depth {
    out.write_string("\t".repeat(d))
    out.write_string("a: 1\n")
  }
  out.to_string()
}

///|
/// Brackets over lines, `depth` deep, with one value inside.
fn open_brackets(depth : Int32, open : String, close : String) -> String {
  let out = StringBuilder()
  out.write_string("a: \{open}\n")
  for d in 1..<depth {
    out.write_string("\t".repeat(d))
    out.write_string(if open == "[" { "[\n" } else { "a: {\n" })
  }
  out.write_string("\t".repeat(depth))
  out.write_string(if open == "[" { "x\n" } else { "x: 1\n" })
  for d = depth; d >= 1; d = d - 1 {
    out.write_string("\t".repeat(d))
    out.write_string("\{close}\n")
  }
  out.to_string()
}

///|
let cases : Array[(String, (Int32) -> String)] = [
  // Lines.
  ("line: plain", n => rep("key: some value here\n", n)),
  ("line: short", n => rep("a: b\n", n)),
  ("line: blank", n => rep("\n", n) + "a: 1\n"),
  ("line: whitespace only", n => rep("  \t  \n", n) + "a: 1\n"),
  ("line: comments", n => rep("# a comment line here\n", n)),
  ("line: comments, tabs", n => rep("\t\t\t\t\t\t\t\t# c\n", n)),
  ("line: crlf", n => rep("key: some value here\r\n", n)),
  ("line: trailing spaces", n => rep("key: v" + " ".repeat(60) + "\n", n)),
  ("line: trailing tabs", n => rep("key: v" + "\t".repeat(60) + "\n", n)),
  ("line: spaces after colon", n => rep("key:" + " ".repeat(60) + "v\n", n)),
  ("line: spaces before colon", n => rep("key" + " ".repeat(60) + ": v\n", n)),
  ("line: bang", n => rep("name!\n", n)),
  ("line: japanese", n => rep("名前: これは日本語の値です\n", n)),
  ("line: emoji", n => rep("k: 😀😀😀😀😀😀😀😀\n", n)),
  ("line: accents", n => rep("clé: valeur élevée à côté\n", n)),
  ("line: upper case and digits", n => rep("KEY_01: VALUE 12345 ABCDE\n", n)),
  ("line: symbols", n => rep("a-b.c$d: !@#$%^&*()_+=<>?/|~`\n", n)),
  ("line: quotes in plain", n => rep("say: he said \"hi\" and \"bye\" x\n", n)),
  (
    "line: backslashes in plain",
    n => rep("path: C:\\Users\\name\\file.txt\n", n),
  ),
  ("line: starts like quoted", n => rep("say: \"yes\" he said\n", n)),
  ("line: starts like list", n => rep("link: [text](https://example.com)\n", n)),
  ("line: colons in name", n => rep("a:b:c:d:e:f:g:h: 1\n", n)),
  ("line: colons in value", n => rep("k: a: b: c: d: e: f\n", n)),
  ("line: quoted", n => rep("key: \"some value here\"\n", n)),
  ("line: quoted, escapes", n => rep("key: \"a\\tb\\nc\\\\d\\\"e\"\n", n)),
  ("line: quoted, \\u", n => rep("key: \"\\u{1F600}\\u{41}\\u{3042}\"\n", n)),
  ("line: quoted empty", n => rep("key: \"\"\n", n)),
  ("line: quoted name", n => rep("\"a name\": value\n", n)),
  ("line: quoted name, escapes", n => rep("\"a\\tname\\\\\": value\n", n)),
  ("line: quoted name, bang", n => rep("\"a name\" !\n", n)),
  // One long line.
  ("long: plain value", n => one("a: ", "x", "", n)),
  ("long: plain words", n => one("a: ", "word ", "end", n)),
  ("long: value of colons", n => one("a: ", "b: ", "c", n)),
  ("long: value of quotes", n => one("a: x", "\"", "x", n)),
  ("long: name", n => one("", "x", ": 1", n)),
  ("long: name of colons", n => one("", "a:", ": 1", n)),
  ("long: name of bangs", n => one("", "a!", "", n)),
  ("long: name, no ending, dash", n => one("- ", "x", "", n)),
  ("long: quoted", n => one("a: \"", "x", "\"", n)),
  ("long: quoted escapes", n => one("a: \"", "\\t", "\"", n)),
  ("long: quoted \\u", n => one("a: \"", "\\u{1F600}", "\"", n)),
  ("long: quoted name", n => one("\"", "x ", "\": 1", n)),
  ("long: starts with [", n => one("a: [", "x, ", "y", n)),
  ("long: starts with {", n => one("a: {", "x: 1, ", "y", n)),
  ("long: trailing spaces", n => one("a: x", " ", "", n)),
  ("long: tabs in value", n => one("a: x", "\t", "x", n)),
  ("long: japanese", n => one("a: ", "あ", "", n)),
  ("long: emoji", n => one("a: ", "😀", "", n)),
  // After `- `.
  ("dash: value", n => rep("- an item value\n", n)),
  ("dash: object", n => rep("- name: value\n", n)),
  ("dash: url", n => rep("- http://example.com/path\n", n)),
  ("dash: time", n => rep("- 9:00\n", n)),
  ("dash: words with colon", n => rep("- hello world: again\n", n)),
  ("dash: ends with bang", n => rep("- Hello world!\n", n)),
  ("dash: bang inside", n => rep("- done!x\n", n)),
  ("dash: quoted then text", n => rep("- \"quoted\" then: text\n", n)),
  ("dash: quoted", n => rep("- \"todo: buy milk\"\n", n)),
  ("dash: dash", n => rep("- - a\n", n)),
  ("dash: number", n => rep("- 12345\n", n)),
  ("dash: nested object", n => rep("- name:\n\tx: 1\n", n)),
  ("dash: with children", n => rep("- value\n\tx: 1\n\ty: 2\n", n)),
  ("dash: many spaces", n => rep("-" + " ".repeat(60) + "v\n", n)),
  ("dash: long words with colon", n => rows("- ", "word ", "x: y", 2000, n)),
  ("dash: long url-like", n => rows("- ", "a:b", "", 2000, n)),
  ("dash: long, bang at end", n => rows("- ", "word ", "end!", 2000, n)),
  // Words and numbers.
  ("word: true false null", n => rep("a: true\nb: false\nc: null\n", n)),
  ("word: inf nan", n => rep("a: inf\nb: -inf\nc: nan\n", n)),
  ("word: nearly words", n => rep("a: True\nb: nul\nc: falsey\nd: NaN\n", n)),
  ("number: integers", n => rep("k: 12345\n", n)),
  ("number: one digit", n => rep("k: 7\n", n)),
  ("number: negative", n => rep("k: -42\n", n)),
  ("number: fractions", n => rep("k: 3.14159\n", n)),
  ("number: exponents", n => rep("k: 1.5e10\n", n)),
  ("number: 15 digits", n => rep("k: 123456789012345\n", n)),
  ("number: 17 digits", n => rep("k: 0.30000000000000004\n", n)),
  ("number: 2^53 + 1", n => rep("k: 9007199254740993\n", n)),
  ("number: 30 digits", n => rep("k: 123456789012345678901234567890\n", n)),
  ("number: long fraction", n => rep("k: 0.12345678901234567890123456789\n", n)),
  ("number: too large", n => rep("k: 1e400\n", n)),
  ("number: too small", n => rep("k: 1e-400\n", n)),
  ("number: large exponent", n => rep("k: 1.7976931348623157e308\n", n)),
  ("number: small exponent", n => rep("k: 5e-324\n", n)),
  ("number: zeros", n => rep("k: 0.000000000000000000001\n", n)),
  ("number: trailing zeros", n => rep("k: 1.50000000000000000000\n", n)),
  ("number: minus zero", n => rep("k: -0\n", n)),
  ("number: nearly, 1.2.3", n => rep("k: 1.2.3\n", n)),
  ("number: nearly, date", n => rep("k: 2026-12-02\n", n)),
  ("number: nearly, 010", n => rep("k: 010\n", n)),
  ("number: nearly, 1e", n => rep("k: 1e\n", n)),
  ("number: nearly, long", n => rep("k: 123456789012345678901234567890x\n", n)),
  ("number: 500 digits", n => rep("k: " + "1234567890".repeat(50) + "\n", n)),
  (
    "number: 500 digit fraction",
    n => rep("k: 0." + "1234567890".repeat(50) + "\n", n),
  ),
  ("long: integer", n => one("k: 1", "0", "", n)),
  ("long: fraction", n => one("k: 0.", "1", "", n)),
  ("long: exponent", n => one("k: 1e", "0", "1", n)),
  ("long: nearly a number", n => one("k: 1", "0", "x", n)),
  // Nesting.
  ("nest: chain 8", n => rep(chain(8), n)),
  ("nest: chain 127", n => rep(chain(127), n)),
  ("nest: stairs 8", n => rep(stairs(8), n)),
  ("nest: stairs 128", n => rep(stairs(128), n)),
  ("nest: one parent, children", n => "p: 1\n" + rep("\tc: 1\n", n)),
  ("nest: one name, nested", n => "p:\n" + rep("\tc: 1\n", n)),
  ("nest: parents of one", n => rep("p: 1\n\tc: 1\n", n)),
  ("nest: comments between", n => rep("p: 1\n# c\n\n\tc: 1\n\t\t# c\n", n)),
  ("nest: deep leaves", n => chain(100) + rep("\t".repeat(100) + "x: 1\n", n)),
  // A value over lines.
  ("multi: short lines", n => "a: \"\n" + rep("\tline\n", n) + "\t\"\n"),
  (
    "multi: long lines",
    n => "a: \"\n" + rows("\t", "word ", "end", 2000, n) + "\t\"\n",
  ),
  ("multi: blank lines", n => "a: \"\n" + rep("\n", n) + "\t\"\n"),
  ("multi: escapes", n => "a: \"\n" + rep("\ta\\tb\\\\c\\\"\n", n) + "\t\"\n"),
  ("multi: quote lines", n => "a: \"\n" + rep("\t\\\"\n", n) + "\t\"\n"),
  (
    "multi: deep tabs",
    n => "a: \"\n" + rep("\t".repeat(40) + "x\n", n) + "\t\"\n",
  ),
  ("multi: many small", n => rep("a: \"\n\tx\n\t\"\n", n)),
  ("multi: many empty", n => rep("a: \"\n\t\"\n", n)),
  (
    "multi: many medium",
    n => rep("a: \"\n" + "\tsome words here\n".repeat(20) + "\t\"\n", n),
  ),
  ("multi: one long line", n => "a: \"\n" + one("\t", "x", "\n", n) + "\t\"\n"),
  ("multi: after dash", n => rep("- \"\n\tx\n\ty\n\t\"\n", n)),
  // Brackets on one line.
  ("inline: short lists", n => rep("r: [a, b, c]\n", n)),
  ("inline: short objects", n => rep("r: {x: 1, y: 2}\n", n)),
  ("inline: empty", n => rep("r: []\ns: {}\n", n)),
  ("inline: after dash", n => rep("- [a, b]\n- {x: 1}\n", n)),
  ("inline: with children", n => rep("r: [a, b]\n\tc: 1\n", n)),
  ("long: list of numbers", n => one("r: [", "1, ", "2]", n)),
  ("long: list of words", n => one("r: [", "word, ", "end]", n)),
  (
    "long: list of long words",
    n => one("r: [", "x".repeat(200) + ", ", "end]", n),
  ),
  ("long: list of two words", n => one("r: [", "two words, ", "end]", n)),
  ("long: list of quoted", n => one("r: [", "\"two words\", ", "\"\"]", n)),
  ("long: list of escapes", n => one("r: [", "\"a\\tb\", ", "\"\"]", n)),
  ("long: list of named", n => one("r: [", "a: 1, ", "a: 1]", n)),
  ("long: list of bangs", n => one("r: [", "a!, ", "a!]", n)),
  ("long: list of quoted names", n => one("r: [", "\"a b\": 1, ", "a: 1]", n)),
  ("long: list of urls", n => one("r: [", "http://e.com/a, ", "9:00]", n)),
  ("long: list, words with colon", n => one("r: [", "a b: c, ", "x]", n)),
  ("long: list, ends with bang", n => one("r: [", "Hello world!, ", "x]", n)),
  ("long: list of lists", n => one("r: [", "[a], ", "[a]]", n)),
  ("long: list of empty lists", n => one("r: [", "[], ", "[]]", n)),
  ("long: list of objects", n => one("r: [", "{a: 1}, ", "{a: 1}]", n)),
  ("long: list, named lists", n => one("r: [", "a: [b], ", "a: [b]]", n)),
  ("long: list, much whitespace", n => one("r: [", "  a  ,  ", "  b  ]", n)),
  ("long: list, tabs", n => one("r: [", "\ta\t,\t", "b]", n)),
  ("long: list, one long word", n => one("r: [", "x", "]", n)),
  ("long: list, one long quoted", n => one("r: [\"", "x", "\"]", n)),
  ("long: list, one long name", n => one("r: [", "x", ": 1]", n)),
  ("long: objects", n => one("r: {", "a: 1, ", "a: 1}", n)),
  ("long: objects, bangs", n => one("r: {", "a!, ", "a!}", n)),
  ("long: objects, quoted names", n => one("r: {", "\"a b\": 1, ", "a: 1}", n)),
  ("long: objects, quoted values", n => one("r: {", "a: \"b c\", ", "a: 1}", n)),
  ("long: objects of lists", n => one("r: {", "a: [b], ", "a: 1}", n)),
  ("long: objects of objects", n => one("r: {", "a: {b: 1}, ", "a: 1}", n)),
  ("long: objects, colons in name", n => one("r: {", "a:b:c: 1, ", "a: 1}", n)),
  ("long: objects, one long name", n => one("r: {", "x", ": 1}", n)),
  ("long: objects, one long value", n => one("r: {a: ", "x", "}", n)),
  (
    "inline: deep lists 128",
    n => rep("r: " + wrap("[", "a", "]", 128) + "\n", n),
  ),
  (
    "inline: deep objects 128",
    n => rep("r: " + wrap("{a: ", "1", "}", 128) + "\n", n),
  ),
  (
    "inline: deep, wide 16",
    n => rep("r: " + wrap("[a, b, ", "c", ", d]", 16) + "\n", n),
  ),
  (
    "inline: deep, wide 128",
    n => rep("r: " + wrap("[a, b, ", "c", ", d]", 128) + "\n", n),
  ),
  (
    "inline: deep named 64",
    n => rep("r: " + wrap("[a: ", "1", "]", 64) + "\n", n),
  ),
  ("inline: rows of 100", n => rows("r: [", "1, ", "2]", 300, n)),
  ("inline: rows of 1000", n => rows("r: [", "1, ", "2]", 3000, n)),
  // Brackets over lines.
  ("open: list", n => "a: [\n" + rep("\titem\n", n) + "\t]\n"),
  ("open: objects", n => "a: {\n" + rep("\tk: v\n", n) + "\t}\n"),
  ("open: list of objects", n => "a: [\n" + rep("\tk: v\n", n) + "\t]\n"),
  ("open: list of urls", n => "a: [\n" + rep("\thttp://e.com/a\n", n) + "\t]\n"),
  ("open: many small lists", n => rep("a: [\n\tx\n\ty\n\t]\n", n)),
  ("open: many small objects", n => rep("a: {\n\tx: 1\n\ty: 2\n\t}\n", n)),
  ("open: many empty", n => rep("a: [\n\t]\nb: {\n\t}\n", n)),
  ("open: deep lists 100", n => rep(open_brackets(100, "[", "]"), n)),
  ("open: deep objects 100", n => rep(open_brackets(100, "{", "}"), n)),
  ("open: with children", n => rep("a: [\n\tx\n\t]\n\tc: 1\n", n)),
  ("open: after dash", n => rep("- [\n\tx\n\t]\n- {\n\ty: 1\n\t}\n", n)),
  (
    "open: inline inside",
    n => "a: [\n" + rep("\t[a, b, {c: 1}]\n", n) + "\t]\n",
  ),
  // The start of the text.
  ("start: byte order mark", n => "\u{FEFF}" + rep("key: value\n", n)),
  ("start: no final line break", n => rep("key: value\n", n) + "last: 1"),
]

///|
/// How many microseconds one `parse` of `text` takes: the smallest of
/// three, each over enough runs to be measured. `None` if it is not read.
fn time(text : String) -> Double? {
  let first = @bench.monotonic_clock_start()
  try @argentum.parse(text) catch {
    error => {
      println("  not read: \{error}")
      return None
    }
  } noraise {
    _ => ()
  }
  let once = @bench.monotonic_clock_end(first)
  let runs = if once <= 0.0 {
    1000
  } else {
    let want = (30000.0 / once).to_int()
    if want < 3 {
      3
    } else if want > 20000 {
      20000
    } else {
      want
    }
  }
  let mut best = @double.infinity
  let mut kept = 0
  for _ in 0..<3 {
    let start = @bench.monotonic_clock_start()
    for _ in 0..<runs {
      kept += (try! @argentum.parse(text)).length()
    }
    let took = @bench.monotonic_clock_end(start) / runs.to_double()
    if took < best {
      best = took
    }
  }
  ignore(kept)
  Some(best)
}

///|
fn main {
  let small = 20000
  let large = small * 16
  println("case\tns/unit small\tns/unit large\tlarge/small")
  for entry in cases {
    let (name, make) = entry
    let a = make(small)
    let b = make(large)
    guard time(a) is Some(ta) && time(b) is Some(tb) else {
      println("\{name}\tFAILED")
      continue
    }
    let na = ta * 1000.0 / a.length().to_double()
    let nb = tb * 1000.0 / b.length().to_double()
    println("\{name}\t\{fixed(na)}\t\{fixed(nb)}\t\{fixed(nb / na)}")
  }
}

///|
/// A number with two digits after the point.
fn fixed(x : Double) -> String {
  let scaled = (x * 100.0 + 0.5).to_int()
  let cents = scaled % 100
  "\{scaled / 100}.\{if cents < 10 { "0" } else { "" }}\{cents}"
}
