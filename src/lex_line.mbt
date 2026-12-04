// A line is a view of the text, without its line break. Nothing is copied.
// Places in a line are counted in UTF-16 code units, the units of a string.
// Everything the format gives a meaning to is one unit.

///|
/// The error for a unit of a line that cannot be written directly, or that
/// is half of a surrogate pair.
fn unwritable(c : UInt16, line : Int32, at : Int32) -> ParseError {
  let kind = match c.to_int() {
    0xFEFF => LateByteOrderMark
    0xFFFE | 0xFFFF as code => NotACharacter(code)
    code => if c.is_surrogate() { HalfPair(code) } else { ControlChar(code) }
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
  /// How many tabs it starts with.
  depth : Int32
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
/// stays in its line. Fails on a character that cannot be written directly,
/// or on half of a surrogate pair, which is not a character.
fn Line::read(
  text : String,
  from : Int32,
  number : Int32,
) -> Line raise ParseError {
  let n = text.length()
  // The tabs it starts with.
  let tabs = for i = from {
    if i < n && text.unsafe_get(i) == '\t' {
      continue i + 1
    }
    break i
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
    if c.is_leading_surrogate() &&
      i + 1 < n &&
      text.unsafe_get(i + 1).is_trailing_surrogate() {
      continue i + 2, marks
    }
    if is_unwritable(c) || c.is_surrogate() {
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
  // A line of whitespace only has no content, and so no depth.
  let depth = if end == from { 0 } else { tabs - from }
  // `unsafe_view` only skips a check: it would refuse a line that starts
  // with the second half of a surrogate pair, but that was an error above.
  {
    text: text.unsafe_view(start=from, end=stop),
    number,
    end: end - from,
    depth,
    marks,
    next,
  }
}

///|
/// Whether the line is passed over: it is blank, or a comment.
fn Line::is_skipped(self : Line) -> Bool {
  self.end == 0 || self.text.unsafe_get(self.depth) == '#'
}

///|
/// Fails if the line is not indented the way a line can be: with tabs only,
/// at most `allowed` of them, and no more than a line can have.
fn Line::check_indent(self : Line, allowed : Int32) -> Unit raise ParseError {
  let s = self.text
  if s[self.depth] == ' ' {
    let after = for i = self.depth {
      if i < self.end && s[i] == ' ' {
        continue i + 1
      }
      break i
    }
    raise fail(SpaceIndent, self.number, self.depth, after)
  }
  if self.depth > allowed {
    raise fail(
      TabsTooDeep(self.depth - allowed),
      self.number,
      allowed,
      self.depth,
    )
  }
  if self.depth > MAX_NESTING {
    raise fail(TooManyTabs, self.number, 0, self.depth)
  }
}
