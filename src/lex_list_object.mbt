// A list object: the `- ` a line starts with, and what follows it.

///|
/// What a line is, by how it starts.
priv enum LineKind {
  /// `name: value`, `name:`, `name!`
  Object
  /// A line that starts with `- `.
  ListObject
}

///|
/// Says what kind of line `s[start:end]` is. It is not empty and does not
/// end with whitespace. What follows is not read: its name, or its value.
fn read_kind(
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
) -> LineKind raise ParseError {
  match read_dash(s, start, end) {
    NoDash => Object
    Alone => raise fail(NothingAfterDash, line, start, end)
    ListObject => ListObject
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
  /// `- ` and a list object.
  ListObject
}

///|
/// Says what the `-` at `s[at]` is, if one is there.
fn read_dash(s : StringView, at : Int32, end : Int32) -> Dash {
  if s.unsafe_get(at) != '-' {
    NoDash
  } else if at + 1 == end {
    Alone
  } else if is_whitespace(s.unsafe_get(at + 1)) {
    ListObject
  } else {
    NoDash
  }
}

///|
/// Where what follows the `- ` at `s[at]` starts in the line.
fn after_dash(s : StringView, at : Int32, end : Int32) -> Int32 {
  skip_whitespace(s, at + 1, end)
}

///|
/// Whether `s[at:end]`, which follows `- `, can be an object: it starts
/// like a quoted name, or a plain name ends in it. If not, it is a value,
/// and nothing more has to be read to know. If so, it is an object only if
/// `read_name` reads it.
///
/// Only the first `- ` makes a list object: another one is in the value.
fn may_be_object(s : StringView, at : Int32, end : Int32) -> Bool {
  s[at] == '"' || plain_name_mark(s, at, end) < end
}

///|
/// Whether a one-line string reads back as itself without quotes after
/// `- `. There, a string that is exactly an object is not read as a value.
fn is_plain_after_dash(s : String) -> Bool {
  let n = s.length()
  is_plain(s) && !is_object(s[:], 0, n)
}

///|
/// Reads the name of a list object inside `[…]`, which starts at `s[at]`,
/// if what is there is exactly an object: `name: value` or `name!`. `None`
/// if it is a value: as after `- ` on a line, text that is not exactly an
/// object is a value.
///
/// A `name:` that no value follows is an error: nothing can be nested in it
/// here.
fn read_inline_list_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> PairName? raise ParseError {
  if at >= end {
    return None
  }
  let first = s.unsafe_get(at)
  if first == '"' {
    return read_quoted_inline_list_name(s, at, end, line)
  }
  // Up to the `:` of the name, or to where the list object ends.
  let (stop, colon) = for i = at {
    if i >= end {
      break (i, false)
    }
    let c = s.unsafe_get(i)
    if c == ',' || c == ']' {
      break (i, false)
    }
    // A bracket is not in a plain name. Reading it as a value says what is
    // wrong with it, or reads the brackets it starts with.
    if c is ('[' | '{' | '}') {
      return None
    }
    if c == ':' && i + 1 < end && is_whitespace(s.unsafe_get(i + 1)) {
      break (i, true)
    }
    continue i + 1
  }
  let to = trim_end_at(s, at, stop)
  if colon || (to > at && s.unsafe_get(to - 1) == ':') {
    // `name: value`, or a `name:` where the list object ends.
    let mark = if colon { stop } else { to - 1 }
    let name_to = trim_end_at(s, at, mark)
    guard is_inline_plain_name(s, at, name_to) else { return None }
    let start = skip_whitespace(s, mark + 1, end)
    if start >= end || s.unsafe_get(start) == ',' || s.unsafe_get(start) == ']' {
      raise no_pair_value(at, mark + 1, line)
    }
    return Some({ text: substring(s, at, name_to), ending: Value, at: start, })
  }
  if to > at && s.unsafe_get(to - 1) == '!' {
    let name_to = trim_end_at(s, at, to - 1)
    guard is_inline_plain_name(s, at, name_to) else { return None }
    return Some({ text: substring(s, at, name_to), ending: Bang, at: stop, })
  }
  None
}

///|
/// Whether `s[at:to]` is a plain name: it is not empty and has no
/// whitespace in it.
fn is_inline_plain_name(s : StringView, at : Int32, to : Int32) -> Bool {
  if to <= at {
    return false
  }
  for i in at..<to {
    if is_whitespace(s.unsafe_get(i)) {
      return false
    }
  }
  true
}

///|
/// Reads a quoted name inside `[…]`, if a `:` or a `!` follows the closing
/// `"` as it follows a name. `None` if what is there is a quoted value.
fn read_quoted_inline_list_name(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> PairName? raise ParseError {
  let close = closing_quote(s, at, end)
  if close == end {
    return None
  }
  let mark = skip_whitespace(s, close + 1, end)
  if mark >= end {
    return None
  }
  if s.unsafe_get(mark) == '!' {
    let rest = skip_whitespace(s, mark + 1, end)
    guard rest >= end || s.unsafe_get(rest) == ',' || s.unsafe_get(rest) == ']' else {
      return None
    }
    return Some({
      text: unescape(s, at + 1, close, line, true),
      ending: Bang,
      at: mark + 1,
    })
  }
  guard s.unsafe_get(mark) == ':' else { return None }
  let ends = mark + 1 >= end ||
    s.unsafe_get(mark + 1) == ',' ||
    s.unsafe_get(mark + 1) == ']'
  guard ends || is_whitespace(s.unsafe_get(mark + 1)) else { return None }
  let start = skip_whitespace(s, mark + 1, end)
  if start >= end || s.unsafe_get(start) == ',' || s.unsafe_get(start) == ']' {
    raise no_pair_value(at, mark + 1, line)
  }
  Some({
    text: unescape(s, at + 1, close, line, true),
    ending: Value,
    at: start,
  })
}

///|
/// Whether a one-line string reads back as itself without quotes as a list
/// object inside `[…]`. There, a string that is exactly an object is not
/// read as a value.
fn is_plain_inline_list_value(s : String) -> Bool {
  guard is_plain_inline_value(s) else { return false }
  // The line number is only for the error, which is dropped.
  try read_inline_list_name(s[:], 0, s.length(), 0) catch {
    _ => false
  } noraise {
    name => name is None
  }
}
