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
/// What a list object inside `[…]` is, by how it starts.
priv enum ListObjectForm {
  /// `name: value`. The value is still to be read.
  Named
  /// `name!`
  NamedNull
  /// A plain value, which has been measured.
  Plain
  /// A quoted value, whose closing `"` has been found.
  Quoted
  /// A value that has not been measured: one in brackets, or one with
  /// something wrong in it.
  Unread
}

///|
/// How a list object inside `[…]` starts. It is passed around as it is,
/// without being kept anywhere else.
#valtype
priv struct ListObjectHead {
  form : ListObjectForm
  /// The name of `name: value` and `name!`. Empty for a value, and for a
  /// plain name that was not asked for as a string of its own.
  name : String
  /// Where a plain value ends, or the index of the closing `"` of a quoted
  /// one.
  to : Int32
  /// After `name: `, where the value starts. After `name!` and after a
  /// plain or a quoted value, the index after it, where `,` or `]` comes.
  at : Int32
}

///|
/// A list object whose value has to be read to know more.
let unread_list_object : ListObjectHead = {
  form: Unread,
  name: "",
  to: 0,
  at: 0,
}

///|
/// Reads how the list object inside `[…]` that starts at `s[at]` starts. It
/// has a name if what is there is exactly an object: `name: value` or
/// `name!`. If not, it is a value: as after `- ` on a line, text that is not
/// exactly an object is a value.
///
/// A plain value is measured on the way, so that it is gone over once.
///
/// A `name:` that no value follows is an error: nothing can be nested in it
/// here.
///
/// `copy` says whether a plain name is wanted as a string of its own. If
/// not, `name` is empty for it, and `plain_name_before` says where it ends.
fn read_inline_list_head(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  copy : Bool,
) -> ListObjectHead raise ParseError {
  if at >= end {
    return unread_list_object
  }
  let first = s.unsafe_get(at)
  if first == '"' {
    return read_quoted_inline_list_head(s, at, end, line)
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
      return unread_list_object
    }
    if c == ':' && i + 1 < end && is_whitespace(s.unsafe_get(i + 1)) {
      break (i, true)
    }
    continue i + 1
  }
  if colon {
    // `name: value`. If the name is not one, the value goes on after the
    // `:`, and has not been measured.
    let name_to = trim_end_at(s, at, stop)
    guard is_inline_plain_name(s, at, name_to) else {
      return unread_list_object
    }
    let start = skip_whitespace(s, stop + 1, end)
    if start >= end || s.unsafe_get(start) == ',' || s.unsafe_get(start) == ']' {
      raise no_pair_value(at, stop + 1, line)
    }
    return {
      form: Named,
      name: if copy {
        substring(s, at, name_to)
      } else {
        ""
      },
      to: 0,
      at: start,
    }
  }
  // The list object ends at `stop`, and no bracket is in it.
  let to = trim_end_at(s, at, stop)
  // An empty value is an error.
  guard to > at else { return unread_list_object }
  let last = s.unsafe_get(to - 1)
  if last == ':' || last == '!' {
    let name_to = trim_end_at(s, at, to - 1)
    if is_inline_plain_name(s, at, name_to) {
      // A `name:` where the list object ends.
      if last == ':' {
        raise no_pair_value(at, to, line)
      }
      return {
        form: NamedNull,
        name: if copy {
          substring(s, at, name_to)
        } else {
          ""
        },
        to: 0,
        at: stop,
      }
    }
  }
  { form: Plain, name: "", to, at: stop, }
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
/// Reads how a list object inside `[…]` that starts with `"` starts. It has
/// a quoted name if a `:` or a `!` follows the closing `"` as it follows a
/// name. If not, it is a quoted value.
fn read_quoted_inline_list_head(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
) -> ListObjectHead raise ParseError {
  let close = closing_quote(s, at, end)
  // Nothing closes the quotes: reading it as a value says so.
  if close == end {
    return unread_list_object
  }
  let value : ListObjectHead = {
    form: Quoted,
    name: "",
    to: close,
    at: close + 1,
  }
  let mark = skip_whitespace(s, close + 1, end)
  if mark >= end {
    return value
  }
  if s.unsafe_get(mark) == '!' {
    let rest = skip_whitespace(s, mark + 1, end)
    guard rest >= end || s.unsafe_get(rest) == ',' || s.unsafe_get(rest) == ']' else {
      return value
    }
    return {
      form: NamedNull,
      name: unescape(s, at + 1, close, line, true),
      to: 0,
      at: mark + 1,
    }
  }
  guard s.unsafe_get(mark) == ':' else { return value }
  let ends = mark + 1 >= end ||
    s.unsafe_get(mark + 1) == ',' ||
    s.unsafe_get(mark + 1) == ']'
  guard ends || is_whitespace(s.unsafe_get(mark + 1)) else { return value }
  let start = skip_whitespace(s, mark + 1, end)
  if start >= end || s.unsafe_get(start) == ',' || s.unsafe_get(start) == ']' {
    raise no_pair_value(at, mark + 1, line)
  }
  {
    form: Named,
    name: unescape(s, at + 1, close, line, true),
    to: 0,
    at: start,
  }
}

///|
/// Whether a one-line string reads back as itself without quotes as a list
/// object inside `[…]`. There, a string that is exactly an object is not
/// read as a value.
fn is_plain_inline_list_value(s : String) -> Bool {
  guard is_plain_inline_value(s) else { return false }
  // The line number is only for the error, which is dropped.
  try read_inline_list_head(s[:], 0, s.length(), 0, false) catch {
    _ => false
  } noraise {
    head => !(head.form is (Named | NamedNull))
  }
}

///|
/// Whether a one-line string reads back as itself without quotes on a line
/// inside `[` over lines. There it is read as after `- `, a line that starts
/// with `#` is a comment, and a line of only `]` closes the brackets.
fn is_plain_list_line(s : String) -> Bool {
  is_plain_after_dash(s) && s.at(0) != '#' && s != "]"
}
