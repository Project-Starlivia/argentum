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
/// Takes the next line, whatever it is. `None` at the end of the text.
fn Lines::next(self : Lines) -> Line? raise ParseError {
  guard self.at < self.all.length() else { return None }
  self.at += 1
  Some(Line::read(self.all[self.at - 1], self.at))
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
    if !line.is_skipped() {
      self.at = before
      return Some(line)
    }
  }
  None
}
