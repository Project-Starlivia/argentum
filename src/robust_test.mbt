// Whatever the text, reading it ends in one of two ways: a tree, or an error
// that points inside the text. A tree that was read can be written, and
// reads back as the same tree.

///|
/// How many code units each line of the text has. A line has at most that
/// many characters.
fn line_lengths(text : String) -> Array[Int32] {
  let lengths : Array[Int32] = [0]
  for i = 0; i < text.length(); i = i + 1 {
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
  for i = 0; i < text.length(); i = i + 1 {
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
    for n = rng.below(24); n > 0; n = n - 1 {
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
    for n = rng.below(40); n > 0; n = n - 1 {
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
test "robust: deep nesting does not overflow the stack while reading" {
  let depth = 100000
  let text = StringBuilder()
  text.write_string("a: ")
  for i = 0; i < depth; i = i + 1 {
    text.write_char('[')
  }
  // One `]` short, so the outermost list is not closed.
  for i = 1; i < depth; i = i + 1 {
    text.write_char(']')
  }
  let unclosed = text.to_string()
  assert_true(
    (Ok(@argentum.parse(unclosed)) catch { e => Err(e) })
    is Err(@argentum.ParseError({ code: ListBracket, .. })),
  )
  let tabs = StringBuilder()
  for i = 0; i < 2000; i = i + 1 {
    for t = 0; t < i; t = t + 1 {
      tabs.write_char('\t')
    }
    tabs.write_string("a: 1\n")
  }
  assert_true(@argentum.parse(tabs.to_string()) is Named(_))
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
