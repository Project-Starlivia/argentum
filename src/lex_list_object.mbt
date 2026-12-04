// A list object: the `- ` a line starts with, and what follows it.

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
    Alone => raise fail(NothingAfterDash, line, start, end)
    ListObject(at) => at
  }
  if !(read_dash(s, at, end) is NoDash) {
    raise fail(DashAfterDash, line, at, at + 1)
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
/// Whether a one-line string reads back as itself without quotes after
/// `- `. There, a string is not read as a value if it is like another list
/// object, or an object.
fn is_plain_after_dash(s : String) -> Bool {
  let n = s.length()
  is_plain(s) &&
  read_dash(s[:], 0, n) is NoDash &&
  object_form(s[:], 0, n) is None
}
