// A line is a view of the text, without its line break. Nothing is copied.
// Places in a line are counted in UTF-16 code units, the units of a string.
// Everything the format gives a meaning to is one unit.

///|
/// The error for a unit of a line that cannot be written directly.
fn unwritable(c : UInt16, line : Int32, at : Int32) -> ParseError {
  let kind = match c.to_int() {
    0xFEFF => LateByteOrderMark
    0xFFFE | 0xFFFF as code => NotACharacter(code)
    code => ControlChar(code)
  }
  fail(kind, line, at, at + 1)
}

///|
/// One line, measured. It is passed around as it is, without being kept
/// anywhere else.
#valtype
priv struct Line {
  /// The line, without its line break.
  text : StringView
  /// Counted from 1.
  number : Int32
  /// Where its content ends: trailing whitespace is ignored.
  end : Int32
  /// Where its content starts: after the whitespace it starts with. 0 for a
  /// blank line.
  indent : Int32
  /// The column of that place: a space is one column, and a tab goes to the
  /// next column that is a multiple of 2. 0 for a blank line.
  column : Int32
  /// How many `\` and `"` it has. Where there is none, the inside of quotes
  /// is read as it is written.
  marks : Int32
  /// Where the line after it starts in the whole text. After the last line,
  /// that is past the end of the text.
  next : Int32
}

///|
/// Cuts the line of `text` that starts at `from`, and measures it, in one
/// pass over it. A line break is LF or CRLF; a CR that is not followed by LF
/// stays in its line. Fails on a character that cannot be written directly.
/// Whether the text is well formed is not looked at: half of a surrogate pair
/// is taken as it is.
fn Line::read(
  text : String,
  from : Int32,
  number : Int32,
) -> Line raise ParseError {
  let n = text.length()
  // The whitespace it starts with, and the column it ends at.
  let (tabs, column) = for i = from, column = 0 {
    if i < n {
      let c = text.unsafe_get(i)
      if c == ' ' {
        continue i + 1, column + 1
      }
      if c == '\t' {
        continue i + 1, next_tab_stop(column)
      }
    }
    break (i, column)
  }
  // Where the line stops, and how many `\` and `"` it has. Nearly every
  // unit is a printable ASCII character: a lower-case letter first, then a
  // space, then the others.
  let (stop, marks) = for i = tabs, marks = 0 {
    if i >= n {
      break (i, marks)
    }
    let c = text.unsafe_get(i)
    if c is (']'..<='~') || c == ' ' || c is ('#'..<='[') {
      continue i + 1, marks
    }
    if c is ('"' | '\\') {
      continue i + 1, marks + 1
    }
    if c is ('!' | '\t') {
      continue i + 1, marks
    }
    if c == '\n' || (c == '\r' && i + 1 < n && text.unsafe_get(i + 1) == '\n') {
      break (i, marks)
    }
    if is_unwritable(c) {
      raise unwritable(c, number, i - from)
    }
    continue i + 1, marks
  }
  // Where its content ends: after the last unit that is not whitespace.
  let end = for i = stop {
    if i > from && text.unsafe_get(i - 1) is (' ' | '\t') {
      continue i - 1
    }
    break i
  }
  let next = if stop >= n {
    n + 1
  } else if text.unsafe_get(stop) == '\n' {
    stop + 1
  } else {
    stop + 2
  }
  // A line of whitespace only has no content, and so no indentation.
  let (indent, column) = if end == from {
    (0, 0)
  } else {
    (tabs - from, column)
  }
  // `unsafe_view` skips a check that would refuse a line that starts with
  // the second half of a surrogate pair.
  {
    text: text.unsafe_view(start=from, end=stop),
    number,
    end: end - from,
    indent,
    column,
    marks,
    next,
  }
}

///|
/// Whether the line is passed over: it is blank, or a comment.
fn Line::is_skipped(self : Line) -> Bool {
  self.end == 0 || self.text.unsafe_get(self.indent) == '#'
}

///|
/// Whether the line is whitespace and then only `c`.
fn Line::is_only(self : Line, c : UInt16) -> Bool {
  self.end == self.indent + 1 && self.text.unsafe_get(self.indent) == c
}

///|
/// The column a tab at `column` goes to: the next one that is a multiple of
/// 2.
fn next_tab_stop(column : Int32) -> Int32 {
  (column / 2 + 1) * 2
}

///|
/// The error for a line that is at the place of no object it can follow. It points
/// at the whitespace the line starts with.
fn unmatched(l : Line) -> ParseError {
  fail(ColumnUnmatched, l.number, 0, l.indent)
}

///|
/// The column of `s[to]`, when `s[from]` is at `column` and `s[from:to]` is
/// whitespace.
fn column_after(
  s : StringView,
  from : Int32,
  column : Int32,
  to : Int32,
) -> Int32 {
  for i = from, column = column {
    if i >= to {
      break column
    }
    let next = if s.unsafe_get(i) == '\t' {
      next_tab_stop(column)
    } else {
      column + 1
    }
    continue i + 1, next
  }
}
