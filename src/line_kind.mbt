// What kind of line a line is: one with a name, or a list item.

///|
/// What a line is, before its value is read.
priv enum LineKind {
  /// `name: value`, `name:`, `name!`
  Named(NamedForm)
  /// `- name: value`, `- name:`, `- name!`
  NamedListItem(NamedForm)
  /// `- value`: where the value starts in the line.
  UnnamedListItem(Int32)
}

///|
/// A name, and what follows it on the line.
priv struct NamedForm {
  name : String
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
    let mut at = start + 2
    while is_whitespace(s[at]) {
      at += 1
    }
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
    let mut after = at
    if is_lower(s[at]) {
      after = at + 1
      while after < end &&
            (is_lower(s[after]) || is_digit(s[after]) || s[after] == '-') {
        after += 1
      }
    }
    if after > at && after < end {
      let name = substring(s, at, after)
      let (from, to) = (at, after + 1)
      if s[after] == '!' && after + 1 == end {
        return NamedListItem({ name, from, to, ending: Bang, })
      }
      if s[after] == ':' && after + 1 == end {
        return NamedListItem({ name, from, to, ending: Colon, })
      }
      if s[after] == ':' && s[after + 1] == ' ' {
        let mut value = after + 2
        while is_whitespace(s[value]) {
          value += 1
        }
        return NamedListItem({ name, from, to, ending: ColonValue(value), })
      }
    }
    return UnnamedListItem(at)
  }
  if !is_lower(s[start]) {
    raise fail(
      NotANode,
      line,
      start,
      start + 1,
      "a line starts with a name or `- `",
      help="a name is a lowercase letter, then lowercase letters, digits, or `-`",
    )
  }
  let mut after = start + 1
  while after < end &&
        (is_lower(s[after]) || is_digit(s[after]) || s[after] == '-') {
    after += 1
  }
  let name = substring(s, start, after)
  let (from, to) = (start, after + 1)
  if after == end || (s[after] != '!' && s[after] != ':') {
    // Point at what follows the name, or at the name when nothing does.
    let (a, b) = if after == end { (start, after) } else { (after, after + 1) }
    raise fail(
      NotANode,
      line,
      a,
      b,
      "no `:` or `!` after the name",
      help="write `name: value`, `name:`, or `name!`",
    )
  }
  if s[after] == '!' {
    if after + 1 != end {
      let mut rest = after + 1
      while is_whitespace(s[rest]) {
        rest += 1
      }
      raise fail(
        AfterBang,
        line,
        rest,
        end,
        "text after `name!`",
        help="`name!` has no value; write `name: value` to give one",
      )
    }
    return Named({ name, from, to, ending: Bang, })
  }
  if after + 1 == end {
    return Named({ name, from, to, ending: Colon, })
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
  let mut value = after + 2
  while is_whitespace(s[value]) {
    value += 1
  }
  Named({ name, from, to, ending: ColonValue(value), })
}
