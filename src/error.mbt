///|
/// The kinds of error. They are the codes of the Errors table in SPEC.md.
#derive(Eq)
pub(all) enum ErrorCode {
  BadUtf8
  BadChar
  Space
  TooDeep
  NotANode
  NoSpace
  NoChildren
  AfterBang
  EmptyItem
  ItemInItem
  Mixed
  UnclosedQuote
  BareQuote
  BadEscape
  ListEmptyItem
  ListBracket
  ListJunk
  ChildOfList
}

///|
/// The code as SPEC.md writes it, such as `bad-utf8`.
pub fn ErrorCode::to_string(self : ErrorCode) -> String {
  match self {
    BadUtf8 => "bad-utf8"
    BadChar => "bad-char"
    Space => "space"
    TooDeep => "too-deep"
    NotANode => "not-a-node"
    NoSpace => "no-space"
    NoChildren => "no-children"
    AfterBang => "after-bang"
    EmptyItem => "empty-item"
    ItemInItem => "item-in-item"
    Mixed => "mixed"
    UnclosedQuote => "unclosed-quote"
    BareQuote => "bare-quote"
    BadEscape => "bad-escape"
    ListEmptyItem => "list-empty-item"
    ListBracket => "list-bracket"
    ListJunk => "list-junk"
    ChildOfList => "child-of-list"
  }
}

///|
pub impl Show for ErrorCode with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
/// Why a file could not be read. `line` is counted from 1.
pub(all) suberror ParseError {
  ParseError(code~ : ErrorCode, line~ : Int32, message~ : String)
}

///|
pub impl Show for ParseError with fn output(self, logger) {
  let ParseError(code~, line~, message~) = self
  logger.write_string("line \{line}: \{message} (\{code})")
}

///|
/// Why a tree could not be written: no `.ag` text reads back as that tree.
pub(all) suberror WriteError {
  WriteError(String)
}

///|
pub impl Show for WriteError with fn output(self, logger) {
  let WriteError(message) = self
  logger.write_string(message)
}
