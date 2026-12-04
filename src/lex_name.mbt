// Where a name is in a line, and what follows it. The reader asks this of a
// line, and the writer asks it of a name or a value it is about to write.

///|
/// What a line is, before its value is read.
priv enum LineKind {
  /// `name: value`, `name:`, `name!`
  Object(Name)
  /// A line that starts with `- `.
  ListObject(ListKind)
}

///|
/// What follows `- `.
priv enum ListKind {
  /// `- name: value`, `- name:`, `- name!`
  Object(Name)
  /// `- value`: where the value starts in the line.
  ValueObject(Int32)
}

///|
/// The name of an object, and what follows it on the line.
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
  /// `name:` and nothing more on the line: the value is nested.
  Nested
  /// `name: …`: where the value starts in the line.
  Value(Int32)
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
    NoDash => return Object(read_name(s, start, end, line))
    Alone =>
      raise fail(
        EmptyListObject,
        line,
        start,
        end,
        "nothing after `-`",
        help="write `- value`; the empty string is `- \"\"`",
      )
    ListObject(at) => at
  }
  if !(read_dash(s, at, end) is NoDash) {
    raise fail(
      ListObjectInListObject,
      line,
      at,
      at + 1,
      "`- ` after `- `",
      help="write a list in a list as `- [a, b]`, and the text as `- \"- a\"`",
    )
  }
  match object_form(s, at, end) {
    Some(name) => ListObject(Object(name))
    None => ListObject(ValueObject(at))
  }
}

///|
/// What a `-` is, by what follows it.
priv enum Dash {
  /// Not the `-` of a list object: another character, or a `-` that something
  /// other than whitespace follows, as in `-x`.
  NoDash
  /// A `-` and nothing more on the line.
  Alone
  /// `- ` and a list object: where what follows the `- ` starts in the line.
  ListObject(Int32)
}

///|
/// Says what the `-` at `s[at]` is, if one is there.
fn read_dash(s : StringView, at : Int32, end : Int32) -> Dash {
  if s[at] != '-' {
    NoDash
  } else if at + 1 == end {
    Alone
  } else if is_whitespace(s[at + 1]) {
    ListObject(skip_whitespace(s, at + 1, end))
  } else {
    NoDash
  }
}

///|
/// Reads `s[at:end]` as an object, if it is exactly one: `name: value`,
/// `name:`, or `name!`. `None` for anything else, which after `- ` is a
/// value. A quoted name that is not well formed is not a name either.
fn object_form(s : StringView, at : Int32, end : Int32) -> Name? {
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
      NotAnObject,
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
        Nested
      } else if is_whitespace(s[mark + 1]) {
        Value(skip_whitespace(s, mark + 1, end))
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
        NotAnObject,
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
  // The first `:` that whitespace or the end of the line follows.
  let colon = for i = at {
    if i >= end {
      break i
    }
    if s[i] == ':' && (i + 1 == end || is_whitespace(s[i + 1])) {
      break i
    }
    continue i + 1
  }
  let mark = if colon < end {
    colon
  } else if s[end - 1] == '!' {
    end - 1
  } else {
    raise no_ending(s, at, end, line)
  }
  // Whitespace between the name and its `:` or `!` is not in the name.
  let name_to = name_end(s, at, mark, line)
  if s[at] == '[' || s[at] == '{' {
    raise fail(
      NotAnObject,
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
    Nested
  } else {
    Value(skip_whitespace(s, mark + 1, end))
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
  let to = trim_end_at(s, at, mark)
  if to == at {
    raise fail(
      NotAnObject,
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
        NotAnObject,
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
    NotAnObject,
    line,
    at,
    end,
    "no `:` or `!` after the name",
    help="write `name: value`, `name:`, or `name!`",
  )
}

///|
/// A name inside `{…}`, and what follows it.
priv struct PairName {
  text : String
  ending : PairEnding
}

///|
/// What follows a name inside `{…}`.
priv enum PairEnding {
  /// `name!`: the index after it, where `,` or `}` comes.
  BangThen(Int32)
  /// `name: value`: where the value starts.
  ValueAt(Int32)
}

///|
/// Reads the name of one pair inside `{…}`, which starts at `s[at]`, up to
/// where its value starts. `s[at]` is not `,` or `}`.
///
/// A name is written as on a line. A plain one ends at the first `:` that
/// whitespace follows; without such a `:`, the pair is `name!`.
fn read_pair_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> PairName raise ParseError {
  if s[at] == '"' {
    return read_quoted_pair_name(s, at, end, line)
  }
  // Up to the `:` of the name, or to where the pair ends.
  let (stop, colon) = for i = at {
    if i >= end || s[i] is (',' | '}') {
      break (i, false)
    }
    if s[i] is ('[' | ']' | '{') {
      raise fail(
        InlineBracket,
        line,
        i,
        i + 1,
        "`\{substring(s, i, i + 1)}` in a name inside `{…}`",
        help="quote the name",
      )
    }
    if s[i] == ':' && i + 1 < end && is_whitespace(s[i + 1]) {
      break (i, true)
    }
    continue i + 1
  }
  if colon {
    let name_to = name_end(s, at, stop, line)
    check_no_whitespace(s, at, name_to, line)
    let start = pair_value_start(s, at, stop, end, line)
    return { text: substring(s, at, name_to), ending: ValueAt(start), }
  }
  let to = trim_end_at(s, at, stop)
  if s[to - 1] == '!' {
    let name_to = name_end(s, at, to - 1, line)
    check_no_whitespace(s, at, name_to, line)
    return { text: substring(s, at, name_to), ending: BangThen(stop), }
  }
  // Neither `name: value` nor `name!`. What it is closest to says which
  // error it is.
  if s[to - 1] == ':' {
    raise no_pair_value(at, to, line)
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
    NotAnObject,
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
fn read_quoted_pair_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> PairName raise ParseError {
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
  // The bracket that closes the inline objects is still ahead, so `mark` is
  // inside the line.
  guard s[mark] is (':' | '!') else {
    raise fail(
      NotAnObject,
      line,
      mark,
      mark + 1,
      "no `:` or `!` after the name",
      help="only whitespace can be between the closing `\"` and the `:` or `!`",
    )
  }
  if s[mark] == ':' {
    return { text, ending: ValueAt(pair_value_start(s, at, mark, end, line)), }
  }
  let rest = skip_whitespace(s, mark + 1, end)
  if rest < end && s[rest] != ',' && s[rest] != '}' {
    let to = trim_end_at(s, rest + 1, inline_value_end(s, rest, end, '}'))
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
fn pair_value_start(
  s : StringView,
  at : Int32,
  mark : Int32,
  end : Int32,
  line : Int32,
) -> Int32 raise ParseError {
  if mark + 1 >= end || s[mark + 1] == ',' || s[mark + 1] == '}' {
    raise no_pair_value(at, mark + 1, line)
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
    raise no_pair_value(at, mark + 1, line)
  }
  start
}

///|
/// The error for a `name:` inside `{…}`, at `[at, to)`, that no value
/// follows.
fn no_pair_value(at : Int32, to : Int32, line : Int32) -> ParseError {
  fail(
    NotAnObject,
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
  if first is ('"' | '#' | '[' | '{') {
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
fn is_plain_pair_name(name : String) -> Bool {
  is_plain_name(name) && !has_bracket_or_comma(name)
}

///|
/// Whether a string has `,`, `[`, `]`, `{`, or `}` in it: what a plain name
/// or value inside brackets cannot have.
fn has_bracket_or_comma(s : String) -> Bool {
  for i in 0..<s.length() {
    if s.at(i) is (',' | '[' | ']' | '{' | '}') {
      return true
    }
  }
  false
}

///|
/// Whether a one-line string reads back as itself without quotes after
/// `- `. There, a string is not read as a value if it is like another list
/// object, or an object.
fn is_plain_after_dash(s : String) -> Bool {
  let n = s.length()
  is_plain(s) &&
  read_dash(s[:], 0, n) is NoDash &&
  object_form(s[:], 0, n) is None
}
