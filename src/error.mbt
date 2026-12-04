///|
/// The kinds of error. They are the codes of the Errors table in SPEC.md.
#derive(Eq, Debug)
pub enum ErrorCode {
  BadChar
  Space
  TooDeep
  TooNested
  NotAnObject
  NoSpace
  NoNested
  AfterBang
  EmptyListObject
  ListObjectInListObject
  Mixed
  UnclosedQuote
  BareQuote
  BadEscape
  InlineEmpty
  InlineBracket
  InlineJunk
}

///|
/// The code as SPEC.md writes it, such as `bad-char`.
pub fn ErrorCode::to_string(self : ErrorCode) -> String {
  match self {
    BadChar => "bad-char"
    Space => "space"
    TooDeep => "too-deep"
    TooNested => "too-nested"
    NotAnObject => "not-an-object"
    NoSpace => "no-space"
    NoNested => "no-nested"
    AfterBang => "after-bang"
    EmptyListObject => "empty-list-object"
    ListObjectInListObject => "list-object-in-list-object"
    Mixed => "mixed"
    UnclosedQuote => "unclosed-quote"
    BareQuote => "bare-quote"
    BadEscape => "bad-escape"
    InlineEmpty => "inline-empty"
    InlineBracket => "inline-bracket"
    InlineJunk => "inline-junk"
  }
}

///|
pub impl Show for ErrorCode with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
/// A place in a file. `line` and `column` are counted from 1.
///
/// A column counts UTF-16 code units, as a string does and as editors do: a
/// tab is one, a character outside the Basic Multilingual Plane (most emoji)
/// is two, and a U+FEFF at the start of the text is not counted.
#derive(Eq, Debug)
pub struct Position {
  line : Int32
  column : Int32
}

///|
/// From `start` up to, but not including, `end`.
#derive(Eq, Debug)
pub struct Span {
  start : Position
  end : Position
}

///|
/// What is wrong with a file, and where.
///
/// More fields may be added later; read the ones you need.
#derive(Eq, Debug)
pub struct Diagnostic {
  /// The kind of error.
  code : ErrorCode
  /// What the error points at. It is at least one character, and today it
  /// is always inside one line.
  span : Span
  /// What is wrong.
  message : String
  /// How to write it instead, when there is something to say.
  help : String?
}

///|
/// The line the diagnostic is reported on, counted from 1.
pub fn Diagnostic::line(self : Diagnostic) -> Int32 {
  self.span.start.line
}

///|
/// One line: `line 2, column 1: a space in the indentation (space)`.
pub impl Show for Diagnostic with fn output(self, logger) {
  let { line, column, } = self.span.start
  logger.write_string(
    "line \{line}, column \{column}: \{self.message} (\{self.code})",
  )
}

///|
/// Why a file could not be read.
#derive(Eq, Debug)
pub suberror ParseError {
  ParseError(Diagnostic)
}

///|
pub impl Show for ParseError with fn output(self, logger) {
  let ParseError(diagnostic) = self
  Show::output(diagnostic, logger)
}

///|
/// Why a tree could not be written: no `.ag` text reads back as that tree.
#derive(Eq, Debug)
pub suberror WriteError {
  WriteError(String)
}

///|
pub impl Show for WriteError with fn output(self, logger) {
  let WriteError(message) = self
  logger.write_string(message)
}

///|
/// An error that points at `s[start:end]` of a line.
fn fail(
  kind : ErrorKind,
  line : Int32,
  start : Int32,
  end : Int32,
) -> ParseError {
  let (code, message, help) = kind.describe()
  let last = if end > start { end } else { start + 1 }
  ParseError({
    code,
    span: {
      start: { line, column: start + 1, },
      end: { line, column: last + 1, },
    },
    message,
    help,
  })
}
