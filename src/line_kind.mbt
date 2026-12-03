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
/// What a `-` is, by what follows it.
priv enum Dash {
  /// Not the `-` of a list item: another character, or a `-` that something
  /// other than whitespace follows, as in `-x`.
  NoDash
  /// A `-` and nothing more on the line.
  Alone
  /// `- ` and an item: where the item starts in the line.
  Item(Int32)
}

///|
/// Says what the `-` at `s[at]` is, if one is there.
fn read_dash(s : StringView, at : Int32, end : Int32) -> Dash {
  if s[at] != '-' {
    NoDash
  } else if at + 1 == end {
    Alone
  } else if is_whitespace(s[at + 1]) {
    Item(skip_whitespace(s, at + 1, end))
  } else {
    NoDash
  }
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
  let at = match read_dash(s, start, end) {
    NoDash => return Named(read_name(s, start, end, line))
    Alone =>
      raise fail(
        EmptyItem,
        line,
        start,
        end,
        "nothing after `-`",
        help="write `- value`; the empty string is `- \"\"`",
      )
    Item(at) => at
  }
  if !(read_dash(s, at, end) is NoDash) {
    raise fail(
      ItemInItem,
      line,
      at,
      at + 1,
      "`- ` after `- `",
      help="write a list in a list as `- [a, b]`, and the text as `- \"- a\"`",
    )
  }
  match named_form(s, at, end) {
    Some(name) => NamedListItem(name)
    None => UnnamedListItem(at)
  }
}

///|
/// Reads `s[at:end]` as a named form, if it is exactly one: `name: value`,
/// `name:`, or `name!`. `None` for anything else, which after `- ` is a
/// value. A quoted name that is not well formed is not a name either.
fn named_form(s : StringView, at : Int32, end : Int32) -> Name? {
  // The line number is only for the error, which is dropped.
  try read_name(s, at, end, 0) catch {
    _ => None
  } noraise {
    name => Some(name)
  }
}

///|
/// Reads `name: value`, `name:`, or `name!`, which starts at `s[at]`, up to
/// where the value starts. The name is plain or quoted. Fails if
/// `s[at:end]` is not one of the three.
fn read_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> Name raise ParseError {
  if s[at] == '"' {
    read_quoted_name(s, at, end, line)
  } else {
    read_plain_name(s, at, end, line)
  }
}

///|
/// Reads a line that starts with a quoted name. Only whitespace can be
/// between the closing `"` and the `:` or `!`.
fn read_quoted_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> Name raise ParseError {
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
  let text = unescape(s, at + 1, close, line, true)
  let mark = skip_whitespace(s, close + 1, end)
  if mark == end {
    raise fail(
      NotANode,
      line,
      at,
      close + 1,
      "no `:` or `!` after the name",
      help="write `name: value`, `name:`, or `name!`",
    )
  }
  let ending = match s[mark] {
    '!' => {
      if mark + 1 != end {
        let rest = skip_whitespace(s, mark + 1, end)
        raise fail(
          AfterBang,
          line,
          rest,
          end,
          "text after `name!`",
          help="`name!` has no value; write `name: value` to give one",
        )
      }
      Bang
    }
    ':' =>
      if mark + 1 == end {
        Colon
      } else if is_whitespace(s[mark + 1]) {
        ColonValue(skip_whitespace(s, mark + 1, end))
      } else {
        raise fail(
          NoSpace,
          line,
          mark + 1,
          mark + 2,
          "no whitespace after `:`",
          help="write `name: value`",
        )
      }
    _ =>
      raise fail(
        NotANode,
        line,
        mark,
        mark + 1,
        "no `:` or `!` after the name",
        help="only whitespace can be between the closing `\"` and the `:` or `!`",
      )
  }
  { text, from: at, to: mark + 1, ending, }
}

///|
/// Reads a line that starts with a plain name. The name ends at the first
/// `:` that whitespace or the end of the line follows. Without such a `:`,
/// it ends at a `!` at the end of the line.
fn read_plain_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> Name raise ParseError {
  let mut mark = at
  while mark < end &&
        !(s[mark] == ':' && (mark + 1 == end || is_whitespace(s[mark + 1]))) {
    mark += 1
  }
  if mark == end {
    if s[end - 1] != '!' {
      raise no_ending(s, at, end, line)
    }
    mark = end - 1
  }
  // Whitespace between the name and its `:` or `!` is not in the name.
  let mut name_to = mark
  while name_to > at && is_whitespace(s[name_to - 1]) {
    name_to -= 1
  }
  if name_to == at {
    raise fail(
      NotANode,
      line,
      mark,
      mark + 1,
      "no name before `\{substring(s, mark, mark + 1)}`",
      help="the empty name is written `\"\"`",
    )
  }
  if s[at] == '[' || s[at] == '{' {
    raise fail(
      NotANode,
      line,
      at,
      at + 1,
      "a name cannot start with `\{substring(s, at, at + 1)}`",
      help="quote the name, as in `\"[x]\": 1`",
    )
  }
  for i in at..<name_to {
    if is_whitespace(s[i]) {
      raise fail(
        NotANode,
        line,
        i,
        skip_whitespace(s, i, name_to),
        "whitespace in the name",
        help="quote the name, as in `\"a b\": 1`",
      )
    }
  }
  let ending = if s[mark] == '!' {
    Bang
  } else if mark + 1 == end {
    Colon
  } else {
    ColonValue(skip_whitespace(s, mark + 1, end))
  }
  { text: substring(s, at, name_to), from: at, to: mark + 1, ending, }
}

///|
/// The error for `s[at:end]`, which does not start with `"` and where no
/// name ends: it has no `:` that whitespace or the end of the line follows,
/// and no `!` at the end. What it is closest to says which error it is.
fn no_ending(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> ParseError {
  if s[at] == '-' {
    return fail(
      NoSpace,
      line,
      at + 1,
      at + 2,
      "no whitespace after `-`",
      help="write `- value`",
    )
  }
  for i in at..<end {
    if s[i] == ':' {
      return fail(
        NoSpace,
        line,
        i + 1,
        i + 2,
        "no whitespace after `:`",
        help="write `name: value`",
      )
    }
  }
  for i in at..<end {
    if s[i] == '!' && is_whitespace(s[i + 1]) {
      return fail(
        AfterBang,
        line,
        skip_whitespace(s, i + 1, end),
        end,
        "text after `name!`",
        help="`name!` has no value; write `name: value` to give one",
      )
    }
  }
  fail(
    NotANode,
    line,
    at,
    end,
    "no `:` or `!` after the name",
    help="write `name: value`, `name:`, or `name!`",
  )
}
