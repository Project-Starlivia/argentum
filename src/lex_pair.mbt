// A pair inside `{…}`: its name, and the `:` or `!` after it.

///|
/// A name inside `{…}`, and what follows it. It is passed around as it is,
/// without being kept anywhere else.
#valtype
priv struct PairName {
  /// Empty for a plain name that was not asked for as a string of its own.
  text : String
  ending : PairEnding
  /// After `name!`, the index after it, where `,` or `}` comes. After
  /// `name: `, where the value starts.
  at : Int32
}

///|
/// What follows a name inside `{…}`.
priv enum PairEnding {
  /// `name!`
  Bang
  /// `name: value`
  Value
}

///|
/// Reads the name of one pair inside `{…}`, which starts at `s[at]`, up to
/// where its value starts. A pair with nothing in it is an error.
///
/// A name is written as on a line. A plain one ends at the first `:` that
/// whitespace follows; without such a `:`, the pair is `name!`.
///
/// `copy` says whether a plain name is wanted as a string of its own. If
/// not, `text` is empty for it, and `plain_name_before` says where it ends.
fn read_pair_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  copy : Bool,
) -> PairName raise ParseError {
  if s[at] is (',' | '}') {
    raise fail(EmptyPair, line, at, at + 1)
  }
  if s[at] == '"' {
    return read_quoted_pair_name(s, at, end, line)
  }
  // Up to the `:` of the name, or to where the pair ends.
  let (stop, colon) = for i = at {
    if i >= end || s[i] is (',' | '}') {
      break (i, false)
    }
    if s[i] is ('[' | ']' | '{') {
      raise fail(BracketInPairName(substring(s, i, i + 1)), line, i, i + 1)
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
    return {
      text: if copy {
        substring(s, at, name_to)
      } else {
        ""
      },
      ending: Value,
      at: start,
    }
  }
  let to = trim_end_at(s, at, stop)
  if s[to - 1] == '!' {
    let name_to = name_end(s, at, to - 1, line)
    check_no_whitespace(s, at, name_to, line)
    return {
      text: if copy {
        substring(s, at, name_to)
      } else {
        ""
      },
      ending: Bang,
      at: stop,
    }
  }
  // Neither `name: value` nor `name!`. What it is closest to says which
  // error it is.
  if s[to - 1] == ':' {
    raise no_pair_value(at, to, line)
  }
  for i in at..<to {
    if s[i] == ':' {
      raise fail(NoSpaceAfterColon, line, i + 1, i + 2)
    }
  }
  for i in at..<to {
    if s[i] == '!' && is_whitespace(s[i + 1]) {
      raise fail(TextAfterBang, line, skip_whitespace(s, i + 1, to), to)
    }
  }
  raise fail(NoColonOrBangInPair, line, at, to)
}

///|
/// Where the plain name that starts at `s[from]` inside brackets ends, when
/// `s[after]` is where its value starts, or what follows its `!`: before the
/// `:` or `!`, and the whitespace before that.
fn plain_name_before(s : StringView, from : Int32, after : Int32) -> Int32 {
  trim_end_at(s, from, trim_end_at(s, from, after) - 1)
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
  let close = closing_quote(s, at, end)
  if close == end {
    raise fail(NameNotClosed, line, at, end)
  }
  let text = unescape(s, at + 1, close, line, true)
  let mark = skip_whitespace(s, close + 1, end)
  // The bracket that closes the inline objects is still ahead, so `mark` is
  // inside the line.
  guard s[mark] is (':' | '!') else {
    raise fail(NoColonOrBangAfterQuoted, line, mark, mark + 1)
  }
  if s[mark] == ':' {
    return {
      text,
      ending: Value,
      at: pair_value_start(s, at, mark, end, line),
    }
  }
  let rest = skip_whitespace(s, mark + 1, end)
  if rest < end && s[rest] != ',' && s[rest] != '}' {
    let to = trim_end_at(s, rest + 1, inline_value_end(s, rest, end, '}'))
    raise fail(TextAfterBang, line, rest, to)
  }
  { text, ending: Bang, at: mark + 1, }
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
    raise fail(NoSpaceAfterColon, line, mark + 1, mark + 2)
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
  fail(NoPairValue, line, at, to)
}

///|
/// Whether a name reads back as itself without quotes inside `{…}`: a plain
/// name without `,`, `[`, `]`, `{`, or `}`.
fn is_plain_pair_name(name : String) -> Bool {
  is_plain_name(name) && !has_bracket_or_comma(name)
}
