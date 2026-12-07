// Every error the reader reports, with what it says. The reader names the
// error and the place; the words are all here.

///|
/// What exactly is wrong. Several of these share a code of SPEC.md.
priv enum ErrorKind {
  // after-bang
  TextAfterBang
  // bad-char
  ControlChar(Int32)
  LateByteOrderMark
  NotACharacter(Int32)
  // empty-list-object
  NothingAfterDash
  // indent-limit
  NestedTooDeep
  // indent-unmatched
  ColumnUnmatched
  // inline-bracket
  BracketInInlineListValue(String)
  BracketInInlineObjectsValue(String)
  BracketInPairName(String)
  InlineListNotClosed
  /// Brackets over lines: whether they are `[`.
  BracketsNotClosed(Bool)
  InlineObjectsNotClosed
  TextAfterInlineList
  TextAfterInlineObjects
  // inline-empty
  EmptyInlineValue
  EmptyPair
  // inline-junk
  JunkInInlineList
  JunkInInlineObjects
  // inline-limit
  InlineListTooDeep
  InlineObjectsTooDeep
  // nested-after-bang
  LineNestedInBang
  // nested-none
  NothingNested(String)
  // no-space
  NoSpaceAfterColon
  NoSpaceAfterDash
  // not-an-object
  NameStartsWith(String)
  NoColonOrBang
  NoColonOrBangAfterQuoted
  NoColonOrBangInPair
  ListObjectInBraces
  NoNameBefore(String)
  NoPairValue
  WhitespaceInName
  // quote-bare
  QuoteInsideQuotes
  // quote-escape
  NothingAfterBackslash
  NotUnicodeEscape
  UnknownEscape(String)
  // quote-indent
  ValueLineIndent
  // quote-unclosed
  ClosingQuoteEscaped
  MultilineNotClosedAtEnd
  NameNotClosed
  QuoteInInlineListNotClosed
  QuoteInInlineObjectsNotClosed
}

///|
/// The code of an error, what is wrong, and how to write it instead, when
/// there is something to say.
fn ErrorKind::describe(self : ErrorKind) -> (ErrorCode, String, String?) {
  match self {
    TextAfterBang =>
      (
        AfterBang,
        "text after `name!`",
        Some("`name!` has no value; write `name: value` to give one"),
      )
    ControlChar(code) =>
      (
        BadChar,
        "control character U+\{hex(code, 4)}",
        Some("write it as `\\u{\{hex(code, 1)}}` inside quotes"),
      )
    LateByteOrderMark =>
      (
        BadChar,
        "U+FEFF after the first character",
        Some("write it as `\\u{\{hex(0xFEFF, 1)}}` inside quotes"),
      )
    NotACharacter(code) =>
      (
        BadChar,
        "U+\{hex(code, 4)} is not a character",
        Some("write it as `\\u{\{hex(code, 1)}}` inside quotes"),
      )
    NothingAfterDash =>
      (
        EmptyListObject,
        "nothing after `-`",
        Some("write `- value`; the empty string is `- \"\"`"),
      )
    NestedTooDeep =>
      (
        IndentLimit,
        "nested more than \{MAX_NESTING} deep",
        Some("lines can be nested at most \{MAX_NESTING} deep"),
      )
    ColumnUnmatched =>
      (
        IndentUnmatched,
        "no line above starts at this column",
        Some(
          "start the line where a line above it starts, or deeper than the line before it",
        ),
      )
    BracketInInlineListValue(bracket) =>
      (
        InlineBracket,
        "`\{bracket}` in a value of an inline list",
        Some("quote the value"),
      )
    BracketInInlineObjectsValue(bracket) =>
      (
        InlineBracket,
        "`\{bracket}` in a value of inline objects",
        Some("quote the value"),
      )
    BracketInPairName(bracket) =>
      (
        InlineBracket,
        "`\{bracket}` in a name of inline objects",
        Some("quote the name"),
      )
    BracketsNotClosed(list) => {
      let (open, close) = if list { ("[", "]") } else { ("{", "}") }
      (
        InlineBracket,
        "the `\{open}` is not closed",
        Some("close it with a line of only `\{close}`"),
      )
    }
    ListObjectInBraces =>
      (
        NotAnObject,
        "a list object inside `{`",
        Some(
          "inside `{`, every line has a name; open with `[` for objects without a name",
        ),
      )
    InlineListNotClosed =>
      (
        InlineBracket,
        "the inline list is not closed",
        Some("add `]`, or quote the value if it is not an inline list"),
      )
    InlineObjectsNotClosed =>
      (
        InlineBracket,
        "the inline objects are not closed",
        Some("add `}`, or quote the value if it is not inline objects"),
      )
    TextAfterInlineList =>
      (
        InlineBracket,
        "text after the inline list",
        Some("quote the value if it is not an inline list"),
      )
    TextAfterInlineObjects =>
      (
        InlineBracket,
        "text after the inline objects",
        Some("quote the value if it is not inline objects"),
      )
    EmptyInlineValue =>
      (
        InlineEmpty,
        "empty value in an inline list",
        Some("write `\"\"` for an empty string"),
      )
    EmptyPair =>
      (
        InlineEmpty,
        "empty object in inline objects",
        Some("write `name: value` or `name!` between the `,`"),
      )
    JunkInInlineList =>
      (
        InlineJunk,
        "text after a quoted value, an inline list, or inline objects",
        Some("only `,` or `]` can follow it"),
      )
    JunkInInlineObjects =>
      (
        InlineJunk,
        "text after a quoted value, an inline list, or inline objects",
        Some("only `,` or `}` can follow it"),
      )
    InlineListTooDeep =>
      (
        InlineLimit,
        "an inline list more than \{MAX_NESTING} deep",
        Some(
          "inline lists and inline objects can be nested at most \{MAX_NESTING} deep together",
        ),
      )
    InlineObjectsTooDeep =>
      (
        InlineLimit,
        "inline objects more than \{MAX_NESTING} deep",
        Some(
          "inline lists and inline objects can be nested at most \{MAX_NESTING} deep together",
        ),
      )
    LineNestedInBang =>
      (
        NestedAfterBang,
        "a line nested in `name!`",
        Some("nothing is nested in `name!`; write `name:` to nest lines in it"),
      )
    NothingNested(name) =>
      (
        NestedNone,
        "nothing is nested in `\{name}:`",
        Some("write `\{name}!` if there is nothing"),
      )
    NoSpaceAfterColon =>
      (NoSpace, "no whitespace after `:`", Some("write `name: value`"))
    NoSpaceAfterDash =>
      (NoSpace, "no whitespace after `-`", Some("write `- value`"))
    NameStartsWith(bracket) =>
      (
        NotAnObject,
        "a name cannot start with `\{bracket}`",
        Some("quote the name, as in `\"[x]\": 1`"),
      )
    NoColonOrBang =>
      (
        NotAnObject,
        "no `:` or `!` after the name",
        Some("write `name: value`, `name:`, or `name!`"),
      )
    NoColonOrBangAfterQuoted =>
      (
        NotAnObject,
        "no `:` or `!` after the name",
        Some(
          "only whitespace can be between the closing `\"` and the `:` or `!`",
        ),
      )
    NoColonOrBangInPair =>
      (
        NotAnObject,
        "no `:` or `!` after the name",
        Some("in inline objects, write `name: value` or `name!`"),
      )
    NoNameBefore(mark) =>
      (
        NotAnObject,
        "no name before `\{mark}`",
        Some("the empty name is written `\"\"`"),
      )
    NoPairValue =>
      (
        NotAnObject,
        "no value after `:`",
        Some("inside brackets, a name without a value is written `name!`"),
      )
    WhitespaceInName =>
      (
        NotAnObject,
        "whitespace in the name",
        Some("quote the name, as in `\"a b\": 1`"),
      )
    QuoteInsideQuotes => (QuoteBare, "`\"` inside quotes", Some("write `\\\"`"))
    NothingAfterBackslash =>
      (QuoteEscape, "nothing after `\\`", Some("write `\\\\` for a `\\`"))
    NotUnicodeEscape =>
      (
        QuoteEscape,
        "not a `\\u{…}` escape",
        Some(
          "write 1 to 6 hex digits of a Unicode scalar value, as in `\\u{1F600}`",
        ),
      )
    UnknownEscape(escape) =>
      (
        QuoteEscape,
        "unknown escape `\{escape}`",
        Some("the escapes are `\\\\`, `\\\"`, `\\n`, `\\t`, and `\\u{…}`"),
      )
    ValueLineIndent =>
      (
        QuoteIndent,
        "the line does not start with the whitespace of the closing line",
        Some("indent the line as the closing `\"` is indented"),
      )
    ClosingQuoteEscaped =>
      (
        QuoteUnclosed,
        "the closing `\"` is escaped",
        Some("write `\\\\` for a `\\` at the end"),
      )
    MultilineNotClosedAtEnd =>
      (
        QuoteUnclosed,
        "the multi-line value is not closed",
        Some("close it with a line of only `\"`"),
      )
    NameNotClosed =>
      (
        QuoteUnclosed,
        "the name has no closing `\"`",
        Some("write `\"name\": value`"),
      )
    QuoteInInlineListNotClosed =>
      (
        QuoteUnclosed,
        "a quote in an inline list is not closed",
        Some("close it with `\"`"),
      )
    QuoteInInlineObjectsNotClosed =>
      (
        QuoteUnclosed,
        "a quote in inline objects is not closed",
        Some("close it with `\"`"),
      )
  }
}
