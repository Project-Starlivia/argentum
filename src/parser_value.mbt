// A value: what is written after `name: ` or `- `, or inside brackets.

///|
/// Reads the value that starts at `l.text[start]` and goes to the end of the
/// line. A multi-line value goes on over the next lines, which are taken.
fn read_value(lines : Lines, l : Line, start : Int32) -> Value raise ParseError {
  let s = l.text
  match line_value_form(s, start, l.end) {
    MultilineOpen => Raw(String(read_multiline(lines, l, start)))
    OneLine(form) => {
      let (value, after) = read_one_line(s, start, l.end, l.number, 0, form)
      check_inline_ends_line(s, start, after, l.end, l.number)
      value
    }
  }
}

///|
/// Reads the value that starts at `s[at]` and is written as `form` says.
/// `depth` says how deep in brackets it is: 0 on a line. Returns the value
/// and the index after it.
fn read_one_line(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
  form : ValueForm,
) -> (Value, Int32) raise ParseError {
  match form {
    Quoted(close) =>
      (Raw(String(unescape(s, at + 1, close, line, true))), close + 1)
    Inline => {
      let (inline, after) = read_inline(s, at, end, line, depth + 1)
      (Inline(inline), after)
    }
    Plain(to~, after~) =>
      (Raw(read_plain(s.unsafe_view(start=at, end=to))), after)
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
  let value : Array[String] = []
  while true {
    guard lines.next() is Some(l) else {
      raise fail(MultilineNotClosedAtEnd, opener.number, at, at + 1)
    }
    match read_value_line(l, opener.depth + 1) {
      Text(text) => value.push(text)
      Close => break
    }
  }
  value.join("\n")
}
