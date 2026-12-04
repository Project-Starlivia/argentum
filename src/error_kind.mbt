// Every error the reader reports, with what it says. The reader names the
// error and the place; the words are all here.

///|
/// What exactly is wrong. Several of these share a code of SPEC.md.
priv enum ErrorKind {
  // after-bang
  LineBelowBang
  TextAfterBang
  // bad-char
  ControlChar(Int32)
  HalfPair(Int32)
  // bad-escape
  NothingAfterBackslash
  NotUnicodeEscape
  UnknownEscape(String)
  // bare-quote
  QuoteInsideQuotes
  // empty-list-object
  NothingAfterDash
  // inline-bracket
  BracketInInlineListValue(String)
  BracketInInlineObjectsValue(String)
  BracketInPairName(String)
  InlineListNotClosed
  InlineObjectsNotClosed
  TextAfterInlineList
  TextAfterInlineObjects
  // inline-empty
  EmptyInlineValue
  EmptyPair
  // inline-junk
  JunkInInlineList
  JunkInInlineObjects
  // list-object-in-list-object
  DashAfterDash
  // mixed
  ListObjectAmongObjects
  ObjectAmongListObjects
  // no-nested
  NothingNested(String)
  // no-space
  NoSpaceAfterColon
  NoSpaceAfterDash
  // not-an-object
  NameStartsWith(String)
  NoColonOrBang
  NoColonOrBangAfterQuoted
  NoColonOrBangInPair
  NoNameBefore(String)
  NoPairValue
  WhitespaceBeforeBang
  WhitespaceInName
  // space
  SpaceIndent
  // too-deep
  TabsTooDeep(Int32)
  // too-nested
  InlineListTooDeep
  InlineObjectsTooDeep
  TooManyTabs
  // unclosed-quote
  ClosingQuoteEscaped
  MultilineNotClosedAtEnd
  MultilineNotClosedBy(Int32)
  NameNotClosed
  QuoteInInlineListNotClosed
  QuoteInInlineObjectsNotClosed
}

///|
/// The code of an error, what is wrong, and how to write it instead, when
/// there is something to say.
fn ErrorKind::describe(self : ErrorKind) -> (ErrorCode, String, String?) {
  match self {
    LineBelowBang =>
      (
        AfterBang,
        "a line below `name!`",
        Some("`name!` has nothing below it; write `name:` to put lines below"),
      )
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
    HalfPair(code) =>
      (BadChar, "half of a surrogate pair, U+\{hex(code, 4)}", None)
    NothingAfterBackslash =>
      (BadEscape, "nothing after `\\`", Some("write `\\\\` for a `\\`"))
    NotUnicodeEscape =>
      (
        BadEscape,
        "not a `\\u{…}` escape",
        Some(
          "write 1 to 6 hex digits of a Unicode scalar value, as in `\\u{1F600}`",
        ),
      )
    UnknownEscape(escape) =>
      (
        BadEscape,
        "unknown escape `\{escape}`",
        Some("the escapes are `\\\\`, `\\\"`, `\\n`, `\\t`, and `\\u{…}`"),
      )
    QuoteInsideQuotes => (BareQuote, "`\"` inside quotes", Some("write `\\\"`"))
    NothingAfterDash =>
      (
        EmptyListObject,
        "nothing after `-`",
        Some("write `- value`; the empty string is `- \"\"`"),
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
        "`\{bracket}` in a value inside `{…}`",
        Some("quote the value"),
      )
    BracketInPairName(bracket) =>
      (
        InlineBracket,
        "`\{bracket}` in a name inside `{…}`",
        Some("quote the name"),
      )
    InlineListNotClosed =>
      (
        InlineBracket,
        "the inline list is not closed",
        Some("add `]`, or quote the value if it is not a list"),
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
        Some("quote the value if it is not a list"),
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
        "empty pair in inline objects",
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
    DashAfterDash =>
      (
        ListObjectInListObject,
        "`- ` after `- `",
        Some(
          "write a list in a list as `- [a, b]`, and the text as `- \"- a\"`",
        ),
      )
    ListObjectAmongObjects =>
      (
        Mixed,
        "a list object among lines without `- `",
        Some("below a line, the lines all start with `- `, or none does"),
      )
    ObjectAmongListObjects =>
      (
        Mixed,
        "a line without `- ` among list objects",
        Some("below a line, the lines all start with `- `, or none does"),
      )
    NothingNested(name) =>
      (
        NoNested,
        "`\{name}:` has nothing below it",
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
        Some("inside `{…}`, write `name: value` or `name!`"),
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
        Some("inside `{…}`, a name without a value is written `name!`"),
      )
    WhitespaceBeforeBang =>
      (NotAnObject, "whitespace before `!`", Some("write `name!`"))
    WhitespaceInName =>
      (
        NotAnObject,
        "whitespace in the name",
        Some("quote the name, as in `\"a b\": 1`"),
      )
    SpaceIndent =>
      (Space, "a space in the indentation", Some("indent with tabs"))
    TabsTooDeep(tabs) =>
      (
        TooDeep,
        "\{tabs} tab(s) too deep",
        Some("a line can be at most one tab deeper than the line before it"),
      )
    InlineListTooDeep =>
      (
        TooNested,
        "an inline list more than \{MAX_NESTING} deep",
        Some("an inline list can be nested at most \{MAX_NESTING} deep"),
      )
    InlineObjectsTooDeep =>
      (
        TooNested,
        "inline objects more than \{MAX_NESTING} deep",
        Some("values in brackets can be nested at most \{MAX_NESTING} deep"),
      )
    TooManyTabs =>
      (
        TooNested,
        "more than \{MAX_NESTING} tabs deep",
        Some("a line can have at most \{MAX_NESTING} tabs"),
      )
    ClosingQuoteEscaped =>
      (
        UnclosedQuote,
        "the closing `\"` is escaped",
        Some("write `\\\\` for a `\\` at the end"),
      )
    MultilineNotClosedAtEnd =>
      (
        UnclosedQuote,
        "the multi-line value is not closed",
        Some("close it with a line of only `\"`, one tab deeper than this line"),
      )
    MultilineNotClosedBy(tabs) =>
      (
        UnclosedQuote,
        "the multi-line value is not closed",
        Some(
          "its lines are at least \{tabs} tab(s) deep, and it ends with a line of only `\"`",
        ),
      )
    NameNotClosed =>
      (
        UnclosedQuote,
        "the name has no closing `\"`",
        Some("write `\"name\": value`"),
      )
    QuoteInInlineListNotClosed =>
      (
        UnclosedQuote,
        "a quote in an inline list is not closed",
        Some("close it with `\"`"),
      )
    QuoteInInlineObjectsNotClosed =>
      (
        UnclosedQuote,
        "a quote in inline objects is not closed",
        Some("close it with `\"`"),
      )
  }
}
