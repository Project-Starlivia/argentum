///|
/// The kinds of error. They are the codes of the Errors table in SPEC.md.
#derive(Eq, Debug)
pub(all) enum ErrorCode {
  AfterBang
  BadChar
  EmptyListObject
  IndentLimit
  IndentUnmatched
  InlineBracket
  InlineEmpty
  InlineJunk
  InlineLimit
  NestedAfterBang
  NestedNone
  NoSpace
  NotAnObject
  QuoteBare
  QuoteEscape
  QuoteIndent
  QuoteUnclosed
}

///|
/// The code as SPEC.md writes it, such as `bad-char`.
pub fn ErrorCode::to_string(self : ErrorCode) -> String {
  match self {
    AfterBang => "after-bang"
    BadChar => "bad-char"
    EmptyListObject => "empty-list-object"
    IndentLimit => "indent-limit"
    IndentUnmatched => "indent-unmatched"
    InlineBracket => "inline-bracket"
    InlineEmpty => "inline-empty"
    InlineJunk => "inline-junk"
    InlineLimit => "inline-limit"
    NestedAfterBang => "nested-after-bang"
    NestedNone => "nested-none"
    NoSpace => "no-space"
    NotAnObject => "not-an-object"
    QuoteBare => "quote-bare"
    QuoteEscape => "quote-escape"
    QuoteIndent => "quote-indent"
    QuoteUnclosed => "quote-unclosed"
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
pub(all) struct Position {
  line : Int32
  column : Int32
}

///|
/// From `start` up to, but not including, `end`.
#derive(Eq, Debug)
pub(all) struct Span {
  start : Position
  end : Position
}

///|
/// What is wrong with a file, and where.
///
/// `parse` makes it. It can also be made by hand, to show with `render` an
/// error that was kept as data.
#derive(Eq, Debug)
pub(all) struct Diagnostic {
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
/// One line: `line 2, column 1: no line above starts at this column (indent-unmatched)`.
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
