///|
/// The error with the line it points at, to show to a person:
///
/// ```text
/// error[bad-escape]: unknown escape `\U`
///  --> shop.ag:2:11
///   |
/// 2 | 	path: "C:\Users"
///   | 	         ^^
///   = help: the escapes are `\\`, `\"`, `\n`, `\t`, and `\u{…}`
/// ```
///
/// `source` is the text that was read. `path` is put before the line number.
pub fn Diagnostic::render(
  self : Diagnostic,
  source : String,
  path? : String,
) -> String {
  let { code, span, message, help, } = self
  let { line, column, } = span.start
  let number = line.to_string()
  let pad = " ".repeat(number.length())
  let out = StringBuilder()
  out.write_string("error[\{code}]: \{message}\n")
  let place = match path {
    Some(path) => "\{path}:\{line}:\{column}"
    None => "\{line}:\{column}"
  }
  out.write_string("\{pad}--> \{place}\n")
  if source_line(source, line) is Some(text) {
    out.write_string("\{pad} |\n")
    out.write_string("\{number} | \{text}\n")
    out.write_string("\{pad} | ")
    // Tabs are kept, so the marks stay under what they point at.
    let mut seen = 0
    for char in text {
      if seen == column - 1 {
        break
      }
      out.write_char(if char == '\t' { '\t' } else { ' ' })
      seen += 1
    }
    // Up to the end of the span, or of the line when the span goes on.
    let marks = if span.end.line == line {
      span.end.column - column
    } else {
      text.char_length() - (column - 1)
    }
    for _ in 0..<(if marks > 1 { marks } else { 1 }) {
      out.write_char('^')
    }
    out.write_char('\n')
  }
  if help is Some(help) {
    out.write_string("\{pad} = help: \{help}\n")
  }
  out.to_string()
}

///|
/// Line `line` of `source`, counted from 1, without its line break and
/// without a leading U+FEFF.
fn source_line(source : String, line : Int32) -> String? {
  let mut number = 1
  for part in source.split("\n") {
    if number == line {
      let text = part.trim_end(chars="\r")
      return Some(
        match text.strip_prefix("\u{FEFF}") {
          Some(rest) if line == 1 => rest.to_owned()
          _ => text.to_owned()
        },
      )
    }
    number += 1
  }
  None
}

///|
/// The error with the line it points at. See `Diagnostic::render`.
pub fn ParseError::render(
  self : ParseError,
  source : String,
  path? : String,
) -> String {
  let ParseError(diagnostic) = self
  diagnostic.render(source, path?)
}
