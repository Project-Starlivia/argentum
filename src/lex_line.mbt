// A line is a view of the text, without its line break. Nothing is copied.
// Places in a line are counted in UTF-16 code units, the units of a string.
// Everything the format gives a meaning to is one unit.

///|
/// Splits the text into lines. A line break is LF or CRLF; a CR that is not
/// followed by LF stays in its line. A leading U+FEFF is dropped.
fn split_lines(text : String) -> Array[StringView] {
  // `unsafe_view` only skips a check: it would refuse a line that starts
  // with the second half of a surrogate pair. Such a line has to be read, so
  // that it is reported as an error. `start` and `end` are inside the text.
  let lines : Array[StringView] = []
  let n = text.length()
  let mut start = if n > 0 && text.at(0) == '\u{FEFF}' { 1 } else { 0 }
  for i in start..<n {
    if text.at(i) == '\n' {
      let end = if i > start && text.at(i - 1) == '\r' { i - 1 } else { i }
      lines.push(text.unsafe_view(start~, end~))
      start = i + 1
    }
  }
  lines.push(text.unsafe_view(start~, end=n))
  lines
}

///|
/// Where the content of a line ends: trailing whitespace is ignored.
fn content_end(s : StringView) -> Int32 {
  s.trim_end(chars=" \t").length()
}

///|
/// How many tabs `s[:end]` starts with: how deep the line is.
fn leading_tabs(s : StringView, end : Int32) -> Int32 {
  for depth = 0 {
    if depth < end && s[depth] == '\t' {
      continue depth + 1
    }
    break depth
  }
}

///|
/// Fails on a character that cannot be written directly, or on half of a
/// surrogate pair, which is not a character.
fn check_chars(s : StringView, line : Int32) -> Unit raise ParseError {
  let n = s.length()
  for i = 0 {
    if i >= n {
      break
    }
    let c = s[i]
    if is_unwritable(c) && c != '\t' {
      let kind = match c.to_int() {
        0xFEFF => LateByteOrderMark
        0xFFFE | 0xFFFF as code => NotACharacter(code)
        code => ControlChar(code)
      }
      raise fail(kind, line, i, i + 1)
    }
    if c.is_leading_surrogate() && i + 1 < n && s[i + 1].is_trailing_surrogate() {
      continue i + 2
    }
    if c.is_surrogate() {
      raise fail(HalfPair(c.to_int()), line, i, i + 1)
    }
    continue i + 1
  }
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
/// Measures a line of the text. Fails on a character that cannot be written
/// directly.
fn Line::read(text : StringView, number : Int32) -> Line raise ParseError {
  check_chars(text, number)
  let end = content_end(text)
  { text, number, end, depth: leading_tabs(text, end), }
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
