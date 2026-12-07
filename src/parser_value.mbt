// The value of a line: what is written after `name: ` or `- `.

///|
/// Reads the value that starts at `l.text[start]` and goes to the end of the
/// line. A multi-line value goes on over the next lines, which are taken.
/// `depth` is how many blocks the line is nested in.
fn read_value(
  lines : Lines,
  l : Line,
  start : Int32,
  depth : Int32,
) -> Value raise ParseError {
  let s = l.text
  match line_value_form(s, start, l.end) {
    MultilineOpen => String(read_multiline(lines, l, start))
    BracketsOpen => Objects(read_brackets(lines, l, start, depth))
    Quoted =>
      String(
        // The two `"` of the value are the only ones: nothing in between
        // is an escape.
        if l.marks == 2 {
          substring(s, start + 1, l.end - 1)
        } else {
          unescape(s, start + 1, l.end - 1, l.number, true)
        },
      )
    Plain => read_plain(s.unsafe_view(start~, end=l.end))
    Inline => {
      let inside = Inside::{ s, end: l.end, line: l.number, at: start, }
      let objects = read_inline(inside, 1)
      check_inline_ends_line(s, start, inside.at, l.end, l.number)
      Objects(objects)
    }
  }
}

///|
/// Reads the lines of a multi-line value, up to the line that closes it: the
/// first line that is whitespace and then only `"`, at any column. `opener`
/// is the line with the opening `"`, which is at `at`.
///
/// The whitespace of the closing line is what every line of the value starts
/// with, so the lines are held until it is read. A blank line is an empty
/// line of the value. Nothing here is a comment or an object.
fn read_multiline(
  lines : Lines,
  opener : Line,
  at : Int32,
) -> String raise ParseError {
  let held : Array[Line] = []
  let mut closing = opener
  while true {
    guard lines.next() else {
      raise fail(MultilineNotClosedAtEnd, opener.number, at, at + 1)
    }
    closing = lines.line
    if closing.is_only('"') {
      break
    }
    held.push(closing)
  }
  let value = StringBuilder(capacity=256)
  for i, l in held {
    if i > 0 {
      value.write_char('\n')
    }
    if l.end == 0 {
      continue
    }
    if !starts_with_indent(l, closing) {
      raise fail(ValueLineIndent, l.number, 0, l.indent)
    }
    write_value_line(value, l, closing.indent)
  }
  value.to_string()
}

///|
/// Whether the line `l` starts with the whitespace that `closing` starts
/// with, unit for unit: a tab and two spaces are not the same here.
fn starts_with_indent(l : Line, closing : Line) -> Bool {
  if l.indent < closing.indent {
    return false
  }
  for i in 0..<closing.indent {
    if l.text.unsafe_get(i) != closing.text.unsafe_get(i) {
      return false
    }
  }
  true
}
