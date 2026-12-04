// The lines of a text, taken one at a time.

///|
/// The lines of a text, and how far they have been read.
priv struct Lines {
  text : StringView
  /// Where the next line starts. Past the end of the text when none is left.
  mut pos : Int32
  /// How many lines have been cut from the text.
  mut number : Int32
  /// How many tabs the last object or list object had: a line can be at most
  /// one deeper. -1 before the first line.
  mut last_depth : Int32
  /// The line that `peek` showed and nothing has taken yet. It is measured
  /// once, however often it is looked at.
  mut peeked : Line?
  /// What kind of line `peeked` is, once that has been read.
  mut kind : LineKind?
}

///|
/// The lines of a text. A U+FEFF at its very start is dropped.
fn Lines::Lines(text : String) -> Lines {
  let start = if text.length() > 0 && text.at(0) == '\u{FEFF}' { 1 } else { 0 }
  {
    text: text[:],
    pos: start,
    number: 0,
    last_depth: -1,
    peeked: None,
    kind: None,
  }
}

///|
/// Takes the next line, whatever it is. `None` at the end of the text.
/// Nothing that `peek` showed is waiting to be taken.
fn Lines::next(self : Lines) -> Line? raise ParseError {
  guard self.pos <= self.text.length() else { return None }
  let (line, next) = cut_line(self.text, self.pos)
  self.pos = next
  self.number += 1
  Some(Line::read(line, self.number))
}

///|
/// Takes the line that `peek` showed: a line `depth` tabs deep.
fn Lines::take(self : Lines, depth : Int32) -> Unit {
  self.peeked = None
  self.kind = None
  self.last_depth = depth
}

///|
/// Looks at the next line that is not blank and not a comment, without
/// taking it. The blank lines and comments before it are passed over.
fn Lines::peek(self : Lines) -> Line? raise ParseError {
  if self.peeked is Some(_) {
    return self.peeked
  }
  while true {
    guard self.next() is Some(line) else { return None }
    if !line.is_skipped() {
      self.peeked = Some(line)
      return self.peeked
    }
  }
  None
}
