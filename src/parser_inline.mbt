// The values written with brackets: an inline list, `[a, b]`, and inline
// objects, `{x: 1, y: 2}`.

///|
/// A line with a value in brackets, and how far it has been read.
priv struct Inside {
  s : StringView
  /// Where the content of the line ends.
  end : Int32
  /// The number of the line.
  line : Int32
  /// Where what is read next starts.
  mut at : Int32
}

///|
/// Reads the value that starts at `inside.at`, which is `[` or `{`, up to
/// after its closing bracket. `depth` says how deep it is nested: 1 for the
/// outermost.
fn read_inline(
  inside : Inside,
  depth : Int32,
) -> Array[Object] raise ParseError {
  let { s, end, line, at: start, } = inside
  check_inline_depth(s, start, line, depth)
  inside.at = skip_whitespace(s, start + 1, end)
  if s[start] == '[' {
    read_inline_list(inside, start, depth)
  } else {
    read_inline_objects(inside, start, depth)
  }
}

///|
/// Reads the list objects of the inline list that opens at `start`, the
/// first of which starts at `inside.at`, up to after the `]`.
fn read_inline_list(
  inside : Inside,
  start : Int32,
  depth : Int32,
) -> Array[Object] raise ParseError {
  let { s, end, line, .. } = inside
  let values : Array[Object] = []
  // `[]`: right after the `[`, a `]` may come instead of a value.
  if inside.at < end && s[inside.at] == ']' {
    inside.at += 1
    return values
  }
  while true {
    values.push(read_inline_list_object(inside, depth))
    let next = read_inline_next(s, start, inside.at, end, line, ']')
    inside.at = next.at
    if next.closed {
      break
    }
  }
  values
}

///|
/// Reads one list object inside `[…]`, which starts at `inside.at`, up to
/// after it. It is read as what follows `- ` on a line: an object if it is
/// exactly one, and a value otherwise.
fn read_inline_list_object(
  inside : Inside,
  depth : Int32,
) -> Object raise ParseError {
  let { s, end, line, at, } = inside
  let head = read_inline_list_head(s, at, end, line, true)
  match head.form {
    Named => {
      inside.at = head.at
      let value = read_inline_value(inside, depth, ']')
      { name: Some(head.name), value, children: None, }
    }
    NamedNull => {
      inside.at = head.at
      { name: Some(head.name), value: null_value, children: None, }
    }
    Plain => {
      inside.at = head.at
      let value = read_plain(s.unsafe_view(start=at, end=head.to))
      { name: None, value, children: None, }
    }
    Quoted => {
      inside.at = head.at
      let value = Value::String(unescape(s, at + 1, head.to, line, true))
      { name: None, value, children: None, }
    }
    Unread =>
      {
        name: None,
        value: read_inline_value(inside, depth, ']'),
        children: None,
      }
  }
}

///|
/// Reads the pairs of the inline objects that open at `start`, the first of
/// which starts at `inside.at`, up to after the `}`.
fn read_inline_objects(
  inside : Inside,
  start : Int32,
  depth : Int32,
) -> Array[Object] raise ParseError {
  let { s, end, line, .. } = inside
  let pairs : Array[Object] = []
  // `{}`: right after the `{`, a `}` may come instead of a pair.
  if inside.at < end && s[inside.at] == '}' {
    inside.at += 1
    return pairs
  }
  while true {
    let { text: name, ending, at, } = read_pair_name(
      s,
      inside.at,
      end,
      line,
      true,
    )
    inside.at = at
    let value = match ending {
      Bang => null_value
      Value => read_inline_value(inside, depth, '}')
    }
    pairs.push({ name: Some(name), value, children: None, })
    let next = read_inline_next(s, start, inside.at, end, line, '}')
    inside.at = next.at
    if next.closed {
      break
    }
  }
  pairs
}

///|
/// Reads one value inside brackets, which starts at `inside.at`, up to after
/// it. `closer` is the bracket that ends what the value is in, `]` or `}`.
fn read_inline_value(
  inside : Inside,
  depth : Int32,
  closer : UInt16,
) -> Value raise ParseError {
  let { s, end, line, at, } = inside
  let { form, to, after, } = inline_value_form(s, at, end, line, closer)
  match form {
    Quoted => {
      inside.at = after
      String(unescape(s, at + 1, to, line, true))
    }
    Inline => Objects(read_inline(inside, depth + 1))
    Plain => {
      inside.at = after
      read_plain(s.unsafe_view(start=at, end=to))
    }
  }
}
