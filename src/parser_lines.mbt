// The lines of a text, taken one at a time.

///|
/// The lines of a text, and how far they have been read.
priv struct Lines {
  text : String
  /// Where the next line starts. Past the end of the text when none is left.
  mut pos : Int32
  /// How many lines have been cut from the text.
  mut number : Int32
  /// The bracket that closes the innermost brackets over lines that are open,
  /// or 0 when none are. A line with only it ends every block inside them.
  mut closer : UInt16
  /// The line last cut from the text: the one `next` took, or the one `peek`
  /// showed. It is measured once, however often it is looked at.
  mut line : Line
  /// Whether `peek` showed `line`, and nothing has taken it yet.
  mut waiting : Bool
}

///|
/// The lines of a text. A U+FEFF at its very start is dropped.
fn Lines::Lines(text : String) -> Lines {
  let start = if text.length() > 0 && text.at(0) == '\u{FEFF}' { 1 } else { 0 }
  {
    text,
    pos: start,
    number: 0,
    closer: 0,
    // No line yet: this one is never looked at.
    line: {
      text: "",
      number: 0,
      end: 0,
      indent: 0,
      column: 0,
      marks: 0,
      next: start,
    },
    waiting: false,
  }
}

///|
/// Takes the next line, whatever it is: it is `self.line`. `false` at the
/// end of the text. Nothing that `peek` showed is waiting to be taken.
fn Lines::next(self : Lines) -> Bool raise ParseError {
  guard self.pos <= self.text.length() else { return false }
  self.number += 1
  let line = Line::read(self.text, self.pos, self.number)
  self.pos = line.next
  self.line = line
  true
}

///|
/// Takes the line that `peek` showed.
fn Lines::take(self : Lines) -> Unit {
  self.waiting = false
}

///|
/// Whether the line `l` closes the innermost brackets over lines that are
/// open: it has only their closing bracket.
fn Lines::is_closer(self : Lines, l : Line) -> Bool {
  self.closer != 0 && l.is_only(self.closer)
}

///|
/// Looks at the next line that is not blank and not a comment, without
/// taking it: it is `self.line`. `false` when there is none. The blank lines
/// and comments before it are passed over.
fn Lines::peek(self : Lines) -> Bool raise ParseError {
  if self.waiting {
    return true
  }
  while self.next() {
    if !self.line.is_skipped() {
      self.waiting = true
      return true
    }
  }
  false
}
