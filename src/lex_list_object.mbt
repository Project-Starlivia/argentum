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
/// Says what the `-` at `s.unsafe_get(at)` is, if one is there.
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
