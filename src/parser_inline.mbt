// The values written with brackets: an inline list, `[a, b]`, and inline
// objects, `{x: 1, y: 2}`.

///|
/// Reads the value that starts at `s[start]`, which is `[` or `{`. `depth`
/// says how deep it is nested: 1 for the outermost. Returns it, and the
/// index after its closing bracket.
fn read_inline(
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
) -> (Inline, Int32) raise ParseError {
  check_inline_depth(s, start, line, depth)
  let first = skip_whitespace(s, start + 1, end)
  if s[start] == '[' {
    let (values, after) = read_inline_list(s, start, first, end, line, depth)
    (List(values), after)
  } else {
    let (pairs, after) = read_inline_objects(s, start, first, end, line, depth)
    (Objects(pairs), after)
  }
}

///|
/// Reads the values of the inline list that opens at `s[start]`, the first
/// of which starts at `s[first]`. Returns them, and the index after the `]`.
fn read_inline_list(
  s : StringView,
  start : Int32,
  first : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
) -> (Array[Value], Int32) raise ParseError {
  let values : Array[Value] = []
  // `[]`: right after the `[`, a `]` may come instead of a value.
  if first < end && s[first] == ']' {
    return (values, first + 1)
  }
  for at = first {
    let (value, after) = read_inline_value(s, at, end, line, depth, ']')
    values.push(value)
    match read_inline_next(s, start, after, end, line, ']') {
      Another(next) => continue next
      Closed(after) => break (values, after)
    }
  }
}

///|
/// Reads the pairs of the inline objects that open at `s[start]`, the first
/// of which starts at `s[first]`. Returns them, and the index after the `}`.
fn read_inline_objects(
  s : StringView,
  start : Int32,
  first : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
) -> (Array[InlinePair], Int32) raise ParseError {
  let pairs : Array[InlinePair] = []
  // `{}`: right after the `{`, a `}` may come instead of a pair.
  if first < end && s[first] == '}' {
    return (pairs, first + 1)
  }
  for at = first {
    let { text: name, ending, } = read_pair_name(s, at, end, line)
    let after = match ending {
      BangThen(after) => {
        pairs.push({ name, value: Raw(Null), })
        after
      }
      ValueAt(at) => {
        let (value, after) = read_inline_value(s, at, end, line, depth, '}')
        pairs.push({ name, value, })
        after
      }
    }
    match read_inline_next(s, start, after, end, line, '}') {
      Another(next) => continue next
      Closed(after) => break (pairs, after)
    }
  }
}

///|
/// Reads one value inside brackets, which starts at `s[at]`. `closer` is the
/// bracket that ends what the value is in, `]` or `}`. Returns the value and
/// the index after it.
fn read_inline_value(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
  closer : UInt16,
) -> (Value, Int32) raise ParseError {
  match inline_value_form(s, at, end, line, closer) {
    Quoted(close) =>
      (Raw(String(unescape(s, at + 1, close, line, true))), close + 1)
    Inline => {
      let (inline, after) = read_inline(s, at, end, line, depth + 1)
      (Inline(inline), after)
    }
    Plain(to~, after~) =>
      (Raw(read_plain(s.unsafe_view(start=at, end=to))), after)
  }
}
