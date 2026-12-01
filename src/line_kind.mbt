// What kind of line a line is: one with a name, or a list item.

///|
/// What a line is, before its value is read.
priv enum LineKind {
  /// `name: value`, `name:`, `name!`
  Named(Name)
  /// `- name: value`, `- name:`, `- name!`
  NamedListItem(Name)
  /// `- value`: where the value starts in the line.
  UnnamedListItem(Int32)
}

///|
/// A name, and what follows it on the line.
priv struct Name {
  text : String
  /// Where the name and its `:` or `!` are in the line, to point at them.
  from : Int32
  to : Int32
  ending : Ending
}

///|
/// What follows a name.
priv enum Ending {
  /// `name!`
  Bang
  /// `name:` and nothing more on the line.
  Colon
  /// `name: …`: where the value starts in the line.
  ColonValue(Int32)
}

///|
/// Reads the part of a line before its value.
/// `s[start:end]` is not empty and does not end with whitespace.
fn read_kind(
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
) -> LineKind raise ParseError {
  if s[start] == '-' {
    let only_bang = end == start + 2 && s[start + 1] == '!'
    if end == start + 1 || only_bang {
      raise fail(
        EmptyItem,
        line,
        start,
        end,
        "nothing after `-`",
        help="write `- value`; the empty string is `- \"\"`",
      )
    }
    if s[start + 1] != ' ' {
      raise fail(
        NoSpace,
        line,
        start + 1,
        start + 2,
        "no space after `-`",
        help="write `- value`",
      )
    }
    let at = skip_whitespace(s, start + 2, end)
    if s[at] == '-' && (at + 1 == end || s[at + 1] == ' ') {
      raise fail(
        ItemInItem,
        line,
        at,
        at + 1,
        "`- ` after `- `",
        help="write a list in a list as `- [a, b]`, and the text as `- \"- a\"`",
      )
    }
    // A line with a name, if what follows has exactly that kind:
    // `name: value`, `name:`, or `name!`. Anything else is a value.
    // A quoted name that is not well formed is a value too.
    let name = read_name(s, at, end, line) catch { _ => None }
    if name is Some((text, after)) && after < end {
      let (from, to) = (at, after + 1)
      if s[after] == '!' && after + 1 == end {
        return NamedListItem({ text, from, to, ending: Bang, })
      }
      if s[after] == ':' && after + 1 == end {
        return NamedListItem({ text, from, to, ending: Colon, })
      }
      if s[after] == ':' && s[after + 1] == ' ' {
        let value = skip_whitespace(s, after + 2, end)
        return NamedListItem({ text, from, to, ending: ColonValue(value), })
      }
    }
    return UnnamedListItem(at)
  }
  let (text, after) = match read_name(s, start, end, line) {
    Some(name) => name
    None =>
      raise fail(
        NotANode,
        line,
        start,
        start + 1,
        "a line starts with a name or `- `",
        help="a name is letters and digits; any other name is quoted, as in `\"a b\": 1`",
      )
  }
  let (from, to) = (start, after + 1)
  if after == end || (s[after] != '!' && s[after] != ':') {
    // Point at what follows the name, or at the name when nothing does.
    let (a, b, help) = if after == end {
      (start, after, "write `name: value`, `name:`, or `name!`")
    } else {
      (
        after,
        after + 1,
        "a name with other characters is quoted, as in `\"a b\": 1`",
      )
    }
    raise fail(NotANode, line, a, b, "no `:` or `!` after the name", help~)
  }
  if s[after] == '!' {
    if after + 1 != end {
      let rest = skip_whitespace(s, after + 1, end)
      raise fail(
        AfterBang,
        line,
        rest,
        end,
        "text after `name!`",
        help="`name!` has no value; write `name: value` to give one",
      )
    }
    return Named({ text, from, to, ending: Bang, })
  }
  if after + 1 == end {
    return Named({ text, from, to, ending: Colon, })
  }
  if s[after + 1] != ' ' {
    raise fail(
      NoSpace,
      line,
      after + 1,
      after + 2,
      "no space after `:`",
      help="write `name: value`",
    )
  }
  let value = skip_whitespace(s, after + 2, end)
  Named({ text, from, to, ending: ColonValue(value), })
}

///|
/// The name that starts at `s[at]`, plain or quoted, and the index after it.
/// `None` if no name starts there.
fn read_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> (String, Int32)? raise ParseError {
  if s[at] != '"' {
    let after = name_end(s, at, end)
    return if after > at {
      Some((substring(s, at, after), after))
    } else {
      None
    }
  }
  guard closing_quote(s, at, end) is Some(close) else {
    raise fail(
      UnclosedQuote,
      line,
      at,
      end,
      "the name has no closing `\"`",
      help="write `\"name\": value`",
    )
  }
  if close == at + 1 {
    raise fail(
      NotANode,
      line,
      at,
      close + 1,
      "an empty name",
      help="a name has at least one character",
    )
  }
  Some((unescape(s, at + 1, close, line, true), close + 1))
}
