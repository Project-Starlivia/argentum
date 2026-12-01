// What one line is: a line with a name, or a list item.

///|
/// What a line says, before its value is read.
priv struct Form {
  /// Written with `- `.
  item : Bool
  name : String?
  /// Where the name and its `:` or `!` are, or the `-` of an item without a name.
  from : Int32
  to : Int32
  /// Where the value starts in the line, if there is one.
  value : Int32?
  bang : Bool
}

///|
/// Reads the part of a line before its value.
/// `s[start:end]` is not empty and does not end with whitespace.
fn read_form(
  s : Array[Int32],
  start : Int32,
  end : Int32,
  line : Int32,
) -> Form raise ParseError {
  if s[start] == 0x2D {
    let only_bang = end == start + 2 && s[start + 1] == 0x21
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
    if s[start + 1] != 0x20 {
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
    if s[at] == 0x2D && (at + 1 == end || s[at + 1] == 0x20) {
      raise fail(
        ItemInItem,
        line,
        at,
        at + 1,
        "`- ` after `- `",
        help="write a list in a list as `- [a, b]`, and the text as `- \"- a\"`",
      )
    }
    // A line with a name, if what follows has exactly that form:
    // `name: value`, `name:`, or `name!`. Anything else is a value.
    let mut after = at
    if is_lower(s[at]) {
      after = at + 1
      while after < end &&
            (is_lower(s[after]) || is_digit(s[after]) || s[after] == 0x2D) {
        after += 1
      }
    }
    if after > at && after < end {
      let name = Some(text_of(s, at, after))
      let (from, to) = (at, after + 1)
      if s[after] == 0x21 && after + 1 == end {
        return { item: true, name, from, to, value: None, bang: true, }
      }
      if s[after] == 0x3A && after + 1 == end {
        return { item: true, name, from, to, value: None, bang: false, }
      }
      if s[after] == 0x3A && s[after + 1] == 0x20 {
        let mut value = after + 2
        while is_whitespace(s[value]) {
          value += 1
        }
        return { item: true, name, from, to, value: Some(value), bang: false, }
      }
    }
    return {
      item: true,
      name: None,
      from: start,
      to: start + 1,
      value: Some(at),
      bang: false,
    }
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
        (is_lower(s[after]) || is_digit(s[after]) || s[after] == 0x2D) {
    after += 1
  }
  let name = Some(text_of(s, start, after))
  let (from, to) = (start, after + 1)
  if after == end || (s[after] != 0x21 && s[after] != 0x3A) {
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
  if s[after] == 0x21 {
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
    return { item: false, name, from, to, value: None, bang: true, }
  }
  if after + 1 == end {
    return { item: false, name, from, to, value: None, bang: false, }
  }
  if s[after + 1] != 0x20 {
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
  { item: false, name, from, to, value: Some(value), bang: false, }
}
