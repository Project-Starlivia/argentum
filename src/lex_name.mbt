// Where a name is in a line, and what follows it. The reader asks this of a
// line, and the writer asks it of a name or a value it is about to write.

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
  let name_to = name_end(s, at, mark, line)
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
  check_no_whitespace(s, at, name_to, line)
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
/// Where the plain name that starts at `s[at]` ends, when its `:` or `!` is
/// at `s[mark]`: the whitespace between them is not in the name. Fails if
/// nothing is left.
fn name_end(
  s : StringView,
  at : Int32,
  mark : Int32,
  line : Int32,
) -> Int32 raise ParseError {
  let mut to = mark
  while to > at && is_whitespace(s[to - 1]) {
    to -= 1
  }
  if to == at {
    raise fail(
      NotANode,
      line,
      mark,
      mark + 1,
      "no name before `\{substring(s, mark, mark + 1)}`",
      help="the empty name is written `\"\"`",
    )
  }
  to
}

///|
/// Fails if the plain name `s[at:to]` has whitespace in it.
fn check_no_whitespace(
  s : StringView,
  at : Int32,
  to : Int32,
  line : Int32,
) -> Unit raise ParseError {
  for i in at..<to {
    if is_whitespace(s[i]) {
      raise fail(
        NotANode,
        line,
        i,
        skip_whitespace(s, i, to),
        "whitespace in the name",
        help="quote the name, as in `\"a b\": 1`",
      )
    }
  }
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

///|
/// A name inside `{…}`, and what follows it.
priv struct InlineName {
  text : String
  ending : InlineEnding
}

///|
/// What follows a name inside `{…}`.
priv enum InlineEnding {
  /// `name!`: the index after it, where `,` or `}` comes.
  BangThen(Int32)
  /// `name: value`: where the value starts.
  ValueAt(Int32)
}

///|
/// Reads the name of one item inside `{…}`, which starts at `s[at]`, up to
/// where its value starts. `s[at]` is not `,` or `}`.
///
/// A name is written as on a line. A plain one ends at the first `:` that
/// whitespace follows; without such a `:`, the item is `name!`.
fn read_inline_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> InlineName raise ParseError {
  if s[at] == '"' {
    return read_quoted_inline_name(s, at, end, line)
  }
  // Up to the `:` of the name, or to where the item ends.
  let mut stop = at
  let mut colon = false
  while stop < end && s[stop] != ',' && s[stop] != '}' {
    let c = s[stop]
    if c == '[' || c == ']' || c == '{' {
      raise fail(
        ListBracket,
        line,
        stop,
        stop + 1,
        "`\{substring(s, stop, stop + 1)}` in a name inside `{…}`",
        help="quote the name",
      )
    }
    if c == ':' && stop + 1 < end && is_whitespace(s[stop + 1]) {
      colon = true
      break
    }
    stop += 1
  }
  if colon {
    let name_to = name_end(s, at, stop, line)
    check_no_whitespace(s, at, name_to, line)
    let start = inline_value_start(s, at, stop, end, line)
    return { text: substring(s, at, name_to), ending: ValueAt(start), }
  }
  let mut to = stop
  while to > at && is_whitespace(s[to - 1]) {
    to -= 1
  }
  if s[to - 1] == '!' {
    let name_to = name_end(s, at, to - 1, line)
    check_no_whitespace(s, at, name_to, line)
    return { text: substring(s, at, name_to), ending: BangThen(stop), }
  }
  // Neither `name: value` nor `name!`. What it is closest to says which
  // error it is.
  if s[to - 1] == ':' {
    raise no_inline_value(at, to, line)
  }
  for i in at..<to {
    if s[i] == ':' {
      raise fail(
        NoSpace,
        line,
        i + 1,
        i + 2,
        "no whitespace after `:`",
        help="write `name: value`",
      )
    }
  }
  for i in at..<to {
    if s[i] == '!' && is_whitespace(s[i + 1]) {
      raise fail(
        AfterBang,
        line,
        skip_whitespace(s, i + 1, to),
        to,
        "text after `name!`",
        help="`name!` has no value; write `name: value` to give one",
      )
    }
  }
  raise fail(
    NotANode,
    line,
    at,
    to,
    "no `:` or `!` after the name",
    help="inside `{…}`, write `name: value` or `name!`",
  )
}

///|
/// Reads a quoted name inside `{…}`. Only whitespace can be between the
/// closing `"` and the `:` or `!`.
fn read_quoted_inline_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> InlineName raise ParseError {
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
  guard mark < end && (s[mark] == ':' || s[mark] == '!') else {
    raise fail(
      NotANode,
      line,
      if mark < end {
        mark
      } else {
        at
      },
      if mark < end {
        mark + 1
      } else {
        close + 1
      },
      "no `:` or `!` after the name",
      help="only whitespace can be between the closing `\"` and the `:` or `!`",
    )
  }
  if s[mark] == ':' {
    return {
      text,
      ending: ValueAt(inline_value_start(s, at, mark, end, line)),
    }
  }
  let rest = skip_whitespace(s, mark + 1, end)
  if rest < end && s[rest] != ',' && s[rest] != '}' {
    let mut to = rest
    while to < end && s[to] != ',' && s[to] != '}' {
      to += 1
    }
    while to > rest + 1 && is_whitespace(s[to - 1]) {
      to -= 1
    }
    raise fail(
      AfterBang,
      line,
      rest,
      to,
      "text after `name!`",
      help="`name!` has no value; write `name: value` to give one",
    )
  }
  { text, ending: BangThen(mark + 1), }
}

///|
/// Where the value of `name: value` starts inside `{…}`, when the name
/// starts at `s[at]` and its `:` is at `s[mark]`. Whitespace follows the
/// `:`, and then a value.
fn inline_value_start(
  s : StringView,
  at : Int32,
  mark : Int32,
  end : Int32,
  line : Int32,
) -> Int32 raise ParseError {
  if mark + 1 >= end || s[mark + 1] == ',' || s[mark + 1] == '}' {
    raise no_inline_value(at, mark + 1, line)
  }
  if !is_whitespace(s[mark + 1]) {
    raise fail(
      NoSpace,
      line,
      mark + 1,
      mark + 2,
      "no whitespace after `:`",
      help="write `name: value`",
    )
  }
  let start = skip_whitespace(s, mark + 1, end)
  if start >= end || s[start] == ',' || s[start] == '}' {
    raise no_inline_value(at, mark + 1, line)
  }
  start
}

///|
/// The error for a `name:` inside `{…}`, at `[at, to)`, that no value
/// follows.
fn no_inline_value(at : Int32, to : Int32, line : Int32) -> ParseError {
  fail(
    NotANode,
    line,
    at,
    to,
    "no value after `:`",
    help="inside `{…}`, a name without a value is written `name!`",
  )
}

///|
/// Whether a name reads back as itself without quotes: it is not empty, has
/// no whitespace and nothing that cannot be written directly, and does not
/// start like something else, a quoted name, a comment, `[`, or `{`.
fn is_plain_name(name : String) -> Bool {
  let n = name.length()
  if n == 0 {
    return false
  }
  let first = name.at(0)
  if first == '"' || first == '#' || first == '[' || first == '{' {
    return false
  }
  for i in 0..<n {
    if is_whitespace(name.at(i)) || is_control(name.at(i)) {
      return false
    }
  }
  true
}

///|
/// Whether a name reads back as itself without quotes inside `{…}`: a plain
/// name without `,`, `[`, `]`, `{`, or `}`.
fn is_plain_inline_name(name : String) -> Bool {
  is_plain_name(name) && !has_bracket_or_comma(name)
}

///|
/// Whether a string has `,`, `[`, `]`, `{`, or `}` in it: what a plain name
/// or value inside brackets cannot have.
fn has_bracket_or_comma(s : String) -> Bool {
  for i in 0..<s.length() {
    let c = s.at(i)
    if c == ',' || c == '[' || c == ']' || c == '{' || c == '}' {
      return true
    }
  }
  false
}

///|
/// Whether a one-line string reads back as itself without quotes after
/// `- `. There, a string is not read as a value if it is like another list
/// item, or a named form.
fn is_plain_after_dash(s : String) -> Bool {
  let n = s.length()
  is_plain(s) &&
  read_dash(s[:], 0, n) is NoDash &&
  named_form(s[:], 0, n) is None
}
