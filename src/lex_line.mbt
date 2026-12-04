// A line is a view of the text, without its line break. Nothing is copied.
// Places in a line are counted in UTF-16 code units, the units of a string.
// Everything the format gives a meaning to is one unit.

///|
/// The line of `text` that starts at `from`, and where the line after it
/// starts. A line break is LF or CRLF; a CR that is not followed by LF stays
/// in its line. After the last line, the next one would start past the end
/// of the text.
fn cut_line(text : StringView, from : Int32) -> (StringView, Int32) {
  // `unsafe_view` only skips a check: it would refuse a line that starts
  // with the second half of a surrogate pair. Such a line has to be read, so
  // that it is reported as an error. `from` and `end` are inside the text.
  let n = text.length()
  for i = from {
    if i >= n {
      break (text.unsafe_view(start=from, end=n), n + 1)
    }
    if text.unsafe_get(i) == '\n' {
      let end = if i > from && text.unsafe_get(i - 1) == '\r' {
        i - 1
      } else {
        i
      }
      break (text.unsafe_view(start=from, end~), i + 1)
    }
    continue i + 1
  }
}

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
/// One line, measured.
priv struct Line {
  text : StringView
  /// Counted from 1.
  number : Int32
  /// Where its content ends: trailing whitespace is ignored.
  end : Int32
  /// How many tabs it starts with.
  depth : Int32
}

///|
/// Measures a line of the text, in one pass over it. Fails on a character
/// that cannot be written directly, or on half of a surrogate pair, which is
/// not a character.
fn Line::read(text : StringView, number : Int32) -> Line raise ParseError {
  let n = text.length()
  // Where the content ends: after the last unit that is not whitespace.
  let mut end = 0
  for i = 0 {
    if i >= n {
      break
    }
    let c = text.unsafe_get(i)
    // The printable ASCII characters first: nearly every unit is one.
    if c is ('!'..<='~') {
      end = i + 1
      continue i + 1
    }
    if c is (' ' | '\t') {
      continue i + 1
    }
    if c.is_leading_surrogate() &&
      i + 1 < n &&
      text.unsafe_get(i + 1).is_trailing_surrogate() {
      end = i + 2
      continue i + 2
    }
    if is_unwritable(c) || c.is_surrogate() {
      raise unwritable(c, number, i)
    }
    end = i + 1
    continue i + 1
  }
  let depth = for depth = 0 {
    if depth < end && text.unsafe_get(depth) == '\t' {
      continue depth + 1
    }
    break depth
  }
  { text, number, end, depth, }
}

///|
/// Whether the line is passed over: it is blank, or a comment.
fn Line::is_skipped(self : Line) -> Bool {
  self.end == 0 || self.text[self.depth] == '#'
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
