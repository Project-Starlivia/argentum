// The lines of a text, taken one at a time.

///|
/// The lines of a text, and how far they have been read.
priv struct Lines {
  all : Array[StringView]
  /// The index of the next line to read.
  mut at : Int32
  /// How many tabs the last line with a name or list object had: a line can be
  /// at most one deeper. -1 before the first line.
  mut last_depth : Int32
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
/// Takes the next line, whatever it is. `None` at the end of the text.
fn Lines::next(self : Lines) -> Line? raise ParseError {
  guard self.at < self.all.length() else { return None }
  let text = self.all[self.at]
  let number = self.at + 1
  self.at += 1
  check_chars(text, number)
  let end = content_end(text)
  Some({ text, number, end, depth: leading_tabs(text, end), })
}

///|
/// Takes the line that `peek` showed: a line `depth` tabs deep.
fn Lines::take(self : Lines, depth : Int32) -> Unit {
  self.at += 1
  self.last_depth = depth
}

///|
/// Looks at the next line that is not blank and not a comment, without
/// taking it. The blank lines and comments before it are passed over.
fn Lines::peek(self : Lines) -> Line? raise ParseError {
  while true {
    let before = self.at
    guard self.next() is Some(line) else { return None }
    if line.end > 0 && line.text[line.depth] != '#' {
      self.at = before
      return Some(line)
    }
  }
  None
}
