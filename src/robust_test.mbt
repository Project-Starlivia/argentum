// Whatever the input, reading it ends in one of two ways: a tree, or an error
// with a line number inside the input. A tree that was read can be written, and
// reads back as the same tree.

///|
fn count_lines(input : Bytes) -> Int32 {
  let mut lines = 1
  for byte in input {
    if byte.to_int() == 0x0A {
      lines += 1
    }
  }
  lines
}

///|
/// How many characters line `line` of the input has, at most: every byte
/// that does not continue a character.
fn width(input : Bytes, line : Int32) -> Int32 {
  let mut number = 1
  let mut count = 0
  for byte in input {
    let b = byte.to_int()
    if b == 0x0A {
      number += 1
    } else if number == line && (b < 0x80 || b > 0xBF) {
      count += 1
    }
  }
  count
}

///|
/// Returns what went wrong, if anything.
fn tree_or_error(input : Bytes) -> String? {
  try @argentum.parse(input) catch {
    @argentum.ParseError({ code, span, message, .. }) => {
      let line = span.start.line
      let column = span.start.column
      let length = span.end.column - column
      if span.end.line != line {
        return Some("\{code}: the span leaves line \{line}")
      }
      if line < 1 || line > count_lines(input) {
        return Some("\{code}: line \{line} is not a line of the input")
      }
      if message.is_empty() {
        return Some("\{code}: no message")
      }
      // The place is inside the line. It may reach one character past the
      // end, where a byte that is not text was found.
      if column < 1 ||
        length < 1 ||
        column + length - 1 > width(input, line) + 1 {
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
fn show_bytes(input : Bytes) -> String {
  let out = StringBuilder()
  for byte in input {
    let b = byte.to_int()
    if b == 0x5C {
      out.write_string("\\\\")
    } else if b >= 0x20 && b < 0x7F {
      out.write_char(b.unsafe_to_char())
    } else {
      let digits = "0123456789abcdef"
      out.write_string("\\x")
      out.write_char(digits.at(b / 16).to_int().unsafe_to_char())
      out.write_char(digits.at(b % 16).to_int().unsafe_to_char())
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
    let input = utf8(text)
    if tree_or_error(input) is Some(problem) {
      failures.push("\{show_bytes(input)}\n  \{problem}")
      continue
    }
    // A string and its bytes are read the same way.
    let from_bytes = Ok(@argentum.parse(input)) catch {
      @argentum.ParseError(found) => Err(found)
    }
    let from_string = Ok(@argentum.parse_string(text)) catch {
      @argentum.ParseError(found) => Err(found)
    }
    let same = match (from_bytes, from_string) {
      (Ok(a), Ok(b)) => a == b
      (Err(a), Err(b)) => a == b
      _ => false
    }
    if !same {
      failures.push("\{show_bytes(input)}\n  read differently as a string")
    }
  }
  report(failures)
}

///|
/// Bytes that mean something, and a few that break UTF-8.
let byte_pieces : Array[Int32] = [
  0x0A, 0x0A, 0x0A, 0x0D, 0x09, 0x09, 0x09, 0x20, 0x20, 0x22, 0x22, 0x5C, 0x5B, 0x5D,
  0x2C, 0x2D, 0x3A, 0x21, 0x23, 0x61, 0x62, 0x7B, 0x7D, 0x75, 0x6E, 0x30, 0x00, 0x7F,
  0x80, 0xBF, 0xC0, 0xC3, 0xA9, 0xE3, 0xED, 0xA0, 0xEF, 0xBB, 0xF0, 0x9F, 0xF4, 0xFF,
]

///|
fn random_byte(rng : Rng) -> Byte {
  if rng.below(4) == 0 {
    rng.below(256).to_byte()
  } else {
    rng.pick(byte_pieces).to_byte()
  }
}

///|
test "robust: random bytes" {
  let rng = Rng::new(0x47)
  let failures : Array[String] = []
  for i = 0; i < 20000 && failures.length() < 5; i = i + 1 {
    let bytes : Array[Byte] = []
    for n = rng.below(40); n > 0; n = n - 1 {
      bytes.push(random_byte(rng))
    }
    let input = Bytes::from_array(bytes)
    if tree_or_error(input) is Some(problem) {
      failures.push("\{show_bytes(input)}\n  \{problem}")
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
    (Ok(@argentum.parse_string(unclosed)) catch { e => Err(e) })
    is Err(@argentum.ParseError({ code: ListBracket, .. })),
  )
  let tabs = StringBuilder()
  for i = 0; i < 2000; i = i + 1 {
    for t = 0; t < i; t = t + 1 {
      tabs.write_char('\t')
    }
    tabs.write_string("a: 1\n")
  }
  assert_true(@argentum.parse_string(tabs.to_string()) is Named(_))
}

///|
test "robust: a lone surrogate in a string is invalid UTF-8" {
  let text = StringBuilder()
  text.write_string("a: 1\nb: ")
  text.write_char((0xDC00).unsafe_to_char())
  assert_true(
    (Ok(@argentum.parse_string(text.to_string())) catch { e => Err(e) })
    is Err(
      @argentum.ParseError(
        { code: BadUtf8, span: { start: { line: 2, .. }, .. }, .. },
      ),
    ),
  )
}
