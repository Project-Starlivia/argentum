// A value: what is written after `name: ` or `- `, or inside brackets.

///|
/// Reads the value that starts at `l.text[start]` and goes to the end of the
/// line. A multi-line value goes on over the next lines, which are taken.
fn read_value(lines : Lines, l : Line, start : Int32) -> Value raise ParseError {
  let s = l.text
  match line_value_form(s, start, l.end) {
    MultilineOpen => Raw(String(read_multiline(lines, l, start)))
    Quoted => Raw(String(unescape(s, start + 1, l.end - 1, l.number, true)))
    Plain => Raw(read_plain(s.unsafe_view(start~, end=l.end)))
    Inline => {
      let inside = Inside::{ s, end: l.end, line: l.number, at: start, }
      let inline = read_inline(inside, 1)
      check_inline_ends_line(s, start, inside.at, l.end, l.number)
      Inline(inline)
    }
  }
}

///|
/// Reads the lines of a multi-line value, up to the line that closes it.
/// `opener` is the line with the opening `"`, which is at `at`.
fn read_multiline(
  lines : Lines,
  opener : Line,
  at : Int32,
) -> String raise ParseError {
  let value = StringBuilder()
  for first = true {
    guard lines.next() else {
      raise fail(MultilineNotClosedAtEnd, opener.number, at, at + 1)
    }
    let l = lines.line
    if read_value_line(l, opener.depth + 1) is Close {
      break
    }
    if !first {
      value.write_char('\n')
    }
    write_value_line(value, l, opener.depth + 1)
    continue false
  }
  value.to_string()
}
