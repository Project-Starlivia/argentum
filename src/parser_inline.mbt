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
fn read_inline(inside : Inside, depth : Int32) -> Inline raise ParseError {
  let { s, end, line, at: start, } = inside
  check_inline_depth(s, start, line, depth)
  inside.at = skip_whitespace(s, start + 1, end)
  if s[start] == '[' {
    List(read_inline_list(inside, start, depth))
  } else {
    Objects(read_inline_objects(inside, start, depth))
  }
}

///|
/// Reads the values of the inline list that opens at `start`, the first of
/// which starts at `inside.at`, up to after the `]`.
fn read_inline_list(
  inside : Inside,
  start : Int32,
  depth : Int32,
) -> Array[Value] raise ParseError {
  let { s, end, line, .. } = inside
  let values : Array[Value] = []
  // `[]`: right after the `[`, a `]` may come instead of a value.
  if inside.at < end && s[inside.at] == ']' {
    inside.at += 1
    return values
  }
  while true {
    values.push(read_inline_value(inside, depth, ']'))
    let next = read_inline_next(s, start, inside.at, end, line, ']')
    inside.at = next.at
    if next.closed {
      break
    }
  }
  values
}

///|
/// Reads the pairs of the inline objects that open at `start`, the first of
/// which starts at `inside.at`, up to after the `}`.
fn read_inline_objects(
  inside : Inside,
  start : Int32,
  depth : Int32,
) -> Array[InlinePair] raise ParseError {
  let { s, end, line, .. } = inside
  let pairs : Array[InlinePair] = []
  // `{}`: right after the `{`, a `}` may come instead of a pair.
  if inside.at < end && s[inside.at] == '}' {
    inside.at += 1
    return pairs
  }
  while true {
    let { text: name, ending, at, } = read_pair_name(s, inside.at, end, line)
    inside.at = at
    let value = match ending {
      Bang => Raw(Null)
      Value => read_inline_value(inside, depth, '}')
    }
    pairs.push({ name, value, })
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
      Raw(String(unescape(s, at + 1, to, line, true)))
    }
    Inline => Inline(read_inline(inside, depth + 1))
    Plain => {
      inside.at = after
      Raw(read_plain(s.unsafe_view(start=at, end=to)))
    }
  }
}
