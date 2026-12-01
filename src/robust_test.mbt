// Whatever the text, reading it ends in one of two ways: a tree, or an error
// that points inside the text. A tree that was read can be written, and
// reads back as the same tree.

///|
/// How many code units each line of the text has. A line has at most that
/// many characters.
fn line_lengths(text : String) -> Array[Int32] {
  let lengths : Array[Int32] = [0]
  for i in 0..<text.length() {
    if text.at(i).to_int() == 0x0A {
      lengths.push(0)
    } else {
      lengths[lengths.length() - 1] += 1
    }
  }
  lengths
}

///|
/// Returns what went wrong, if anything.
fn tree_or_error(text : String) -> String? {
  try @argentum.parse(text) catch {
    @argentum.ParseError({ code, span, message, .. }) => {
      let line = span.start.line
      let column = span.start.column
      let length = span.end.column - column
      let lengths = line_lengths(text)
      if span.end.line != line {
        return Some("\{code}: the span leaves line \{line}")
      }
      if line < 1 || line > lengths.length() {
        return Some("\{code}: line \{line} is not a line of the text")
      }
      if message.is_empty() {
        return Some("\{code}: no message")
      }
      if column < 1 || length < 1 || column + length - 1 > lengths[line - 1] {
        return Some(
          "\{code}: \{line}:\{column}+\{length} is not inside the line",
        )
      }
      None
    }
  } noraise {
    tree => round_trip(tree)
  }
}

///|
/// The text with everything but printable ASCII written as `\u{…}`.
fn show_text(text : String) -> String {
  let out = StringBuilder()
  let digits = "0123456789abcdef"
  for i in 0..<text.length() {
    let c = text.at(i).to_int()
    if c == 0x5C {
      out.write_string("\\\\")
    } else if c >= 0x20 && c < 0x7F {
      out.write_char(c.unsafe_to_char())
    } else {
      out.write_string("\\u{")
      for shift in [12, 8, 4, 0] {
        out.write_char(digits.at((c >> shift) & 0xF).to_int().unsafe_to_char())
      }
      out.write_string("}")
    }
  }
  out.to_string()
}

///|
/// Pieces that files are made of.
let text_pieces : Array[String] = [
  "\n", "\n", "\n", "\n", "\r\n", "\r", "\t", "\t", "\t", "\t\t", " ", " ", "  ",
  "a", "b", "name", "a-1", "A", "1", ":", ": ", ": ", "!", "-", "- ", "- ", "#",
  "\"", "\"", "\"", ": \"\n", "- \"\n", "\t\"\n", "\\", "\\\"", "\\n", "\\t", "\\u{",
  "\\u{41}", "\\u{D800}", "}", "[", "[", "]", "]", ",", ", ", "[]", "[a, b]", "x y",
  "é", "日本", "😀", "\u{FEFF}", "\u{0}", "\u{1}", "\u{7F}",
]

///|
test "robust: random text" {
  let rng = Rng::new(0xA9)
  let failures : Array[String] = []
  for i = 0; i < 20000 && failures.length() < 5; i = i + 1 {
    let text = StringBuilder()
    for _ in 0..<rng.below(24) {
      text.write_string(rng.pick(text_pieces))
    }
    let text = text.to_string()
    if tree_or_error(text) is Some(problem) {
      failures.push("\{show_text(text)}\n  \{problem}")
    }
  }
  report(failures)
}

///|
/// Code units that mean something, and halves of surrogate pairs.
let unit_pieces : Array[Int32] = [
  0x0A, 0x0A, 0x0A, 0x0D, 0x09, 0x09, 0x09, 0x20, 0x20, 0x22, 0x22, 0x5C, 0x5B, 0x5D,
  0x2C, 0x2D, 0x3A, 0x21, 0x23, 0x61, 0x62, 0x7B, 0x7D, 0x75, 0x6E, 0x30, 0x00, 0x7F,
  0xE9, 0x65E5, 0xFEFF, 0xD83D, 0xDE00, 0xD800, 0xDBFF, 0xDC00, 0xDFFF,
]

///|
test "robust: random code units" {
  let rng = Rng::new(0x47)
  let failures : Array[String] = []
  for i = 0; i < 20000 && failures.length() < 5; i = i + 1 {
    let text = StringBuilder()
    for _ in 0..<rng.below(40) {
      let unit = if rng.below(4) == 0 {
        rng.below(0x10000)
      } else {
        rng.pick(unit_pieces)
      }
      text.write_char(unit.unsafe_to_char())
    }
    let text = text.to_string()
    if tree_or_error(text) is Some(problem) {
      failures.push("\{show_text(text)}\n  \{problem}")
    }
  }
  report(failures)
}

///|
/// `lines` lines, each one tab deeper than the one before: the first has no
/// tab, the last has `lines - 1`.
fn stairs(lines : Int32) -> String {
  let out = StringBuilder()
  for i in 0..<lines {
    for _ in 0..<i {
      out.write_char('\t')
    }
    out.write_string(if i == lines - 1 { "a: 1\n" } else { "a:\n" })
  }
  out.to_string()
}

///|
/// `a: [[…]]` with `depth` brackets.
fn brackets(depth : Int32) -> String {
  "a: " + "[".repeat(depth) + "]".repeat(depth)
}

///|
test "robust: nesting has a limit, so deep input is an error and not a crash" {
  // A line has at most 128 tabs.
  assert_true(@argentum.parse(stairs(129)) is [Named(_)])
  assert_eq(place(stairs(130)), "too-nested 130:1+129")
  // A value list is nested at most 128 deep. The 129th `[` is at column 132.
  assert_true(@argentum.parse(brackets(128)) is [Named(_)])
  assert_eq(place(brackets(129)), "too-nested 1:132+1")
  // Far past the limit, it is still the same error.
  assert_eq(place(stairs(3000)), "too-nested 130:1+129")
  assert_eq(place(brackets(100000)), "too-nested 1:132+1")
  // The two are counted apart.
  let both = StringBuilder()
  both.write_string(stairs(129))
  both.write_string("\t".repeat(128))
  both.write_string("b: ")
  both.write_string("[".repeat(128) + "]".repeat(128))
  assert_true(@argentum.parse(both.to_string()) is [Named(_)])
  // A jump of more than one tab is too-deep, whatever the depth.
  assert_eq(place("a:\n" + "\t".repeat(200) + "b: 1"), "too-deep 2:2+199")
}

///|
test "robust: half of a surrogate pair is a character that cannot be written" {
  let text = StringBuilder()
  text.write_string("a: 1\nb: ")
  text.write_char((0xDC00).unsafe_to_char())
  assert_true(
    (Ok(@argentum.parse(text.to_string())) catch { e => Err(e) })
    is Err(
      @argentum.ParseError(
        { code: BadChar, span: { start: { line: 2, .. }, .. }, .. },
      ),
    ),
  )
}
