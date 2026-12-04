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
  if s[start] == '[' {
    let (after, values) = read_inline_list(s, start, end, line, depth)
    (List(values), after)
  } else {
    let (after, pairs) = read_inline_objects(s, start, end, line, depth)
    (Objects(pairs), after)
  }
}

///|
/// Reads an inline list that starts at `s[start] == '['`. Returns the index
/// after its `]`, and its values.
fn read_inline_list(
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
) -> (Int32, Array[Value]) raise ParseError {
  if depth > MAX_NESTING {
    raise fail(
      TooNested,
      line,
      start,
      start + 1,
      "an inline list more than \{MAX_NESTING} deep",
      help="an inline list can be nested at most \{MAX_NESTING} deep",
    )
  }
  let values : Array[Value] = []
  let mut i = skip_whitespace(s, start + 1, end)
  // `[]`: right after the `[`, a `]` may come instead of a value.
  if i < end && s[i] == ']' {
    return (i + 1, values)
  }
  while true {
    let (value, after) = read_inline_value(s, i, end, line, depth, ']')
    values.push(value)
    // After a value: `,` and another value, or the `]` that ends the list.
    i = skip_whitespace(s, after, end)
    if i >= end {
      raise fail(
        InlineBracket,
        line,
        start,
        end,
        "the inline list is not closed",
        help="add `]`, or quote the value if it is not a list",
      )
    }
    match s[i] {
      ',' => i = skip_whitespace(s, i + 1, end)
      ']' => break
      _ =>
        raise fail(
          InlineJunk,
          line,
          i,
          junk_end(s, i, end, ']'),
          "text after a quoted value, an inline list, or inline objects",
          help="only `,` or `]` can follow it",
        )
    }
  }
  (i + 1, values)
}

///|
/// Reads inline objects that start at `s[start] == '{'`. Returns the index
/// after their `}`, and the pairs.
fn read_inline_objects(
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
) -> (Int32, Array[InlinePair]) raise ParseError {
  if depth > MAX_NESTING {
    raise fail(
      TooNested,
      line,
      start,
      start + 1,
      "inline objects more than \{MAX_NESTING} deep",
      help="values in brackets can be nested at most \{MAX_NESTING} deep",
    )
  }
  let pairs : Array[InlinePair] = []
  let mut i = skip_whitespace(s, start + 1, end)
  // `{}`: right after the `{`, a `}` may come instead of a value.
  if i < end && s[i] == '}' {
    return (i + 1, pairs)
  }
  while true {
    if i >= end || s[i] == ',' || s[i] == '}' {
      // Past the end, the inline objects are not closed: that is said below.
      if i < end {
        raise fail(
          InlineEmpty,
          line,
          i,
          i + 1,
          "empty pair in inline objects",
          help="write `name: value` or `name!` between the `,`",
        )
      }
    } else {
      let { text: name, ending, } = read_pair_name(s, i, end, line)
      match ending {
        BangThen(after) => {
          pairs.push({ name, value: Raw(Null), })
          i = after
        }
        ValueAt(at) => {
          let (value, after) = read_inline_value(s, at, end, line, depth, '}')
          pairs.push({ name, value, })
          i = after
        }
      }
    }
    // After a value: `,` and another value, or the `}` that ends them.
    i = skip_whitespace(s, i, end)
    if i >= end {
      raise fail(
        InlineBracket,
        line,
        start,
        end,
        "the inline objects are not closed",
        help="add `}`, or quote the value if it is not inline objects",
      )
    }
    match s[i] {
      ',' => i = skip_whitespace(s, i + 1, end)
      '}' => break
      _ =>
        raise fail(
          InlineJunk,
          line,
          i,
          junk_end(s, i, end, '}'),
          "text after a quoted value, an inline list, or inline objects",
          help="only `,` or `}` can follow it",
        )
    }
  }
  (i + 1, pairs)
}

///|
/// Reads one value inside brackets, which starts at `s[at]`: a quoted value,
/// an inline list, inline objects, or a plain value. `closer` is the bracket
/// that ends what the value is in, `]` or `}`. Returns the value and the
/// index after it.
fn read_inline_value(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
  closer : UInt16,
) -> (Value, Int32) raise ParseError {
  if at < end && s[at] is ('[' | '{') {
    let (inline, after) = read_inline(s, at, end, line, depth + 1)
    return (Inline(inline), after)
  }
  if at < end && s[at] == '"' {
    guard closing_quote(s, at, end) is Some(close) else {
      raise fail(
        UnclosedQuote,
        line,
        at,
        end,
        if closer == ']' {
          "a quote in an inline list is not closed"
        } else {
          "a quote in inline objects is not closed"
        },
        help="close it with `\"`",
      )
    }
    return (Raw(String(unescape(s, at + 1, close, line, false))), close + 1)
  }
  // Plain: up to the next `,` or the closing bracket, without the
  // whitespace around it.
  let after = for i = at {
    if i >= end || s[i] == ',' || s[i] == closer {
      break i
    }
    if s[i] is ('[' | ']' | '{' | '}') {
      raise fail(
        InlineBracket,
        line,
        i,
        i + 1,
        if closer == ']' {
          "`\{substring(s, i, i + 1)}` in a value of an inline list"
        } else {
          "`\{substring(s, i, i + 1)}` in a value inside `{…}`"
        },
        help=if closer == ']' { "quote the value" } else { "quote the value" },
      )
    }
    continue i + 1
  }
  let to = trim_end_at(s, at, after)
  if to == at {
    raise fail(
      InlineEmpty,
      line,
      after,
      after + 1,
      "empty value in an inline list",
      help="write `\"\"` for an empty string",
    )
  }
  (Raw(read_plain(substring(s, at, to))), after)
}

///|
/// Where the text that starts at `s[from]`, and should not be there, ends:
/// before the next `,` or `closer`, without the whitespace before that.
fn junk_end(
  s : StringView,
  from : Int32,
  end : Int32,
  closer : UInt16,
) -> Int32 {
  trim_end_at(s, from + 1, inline_value_end(s, from, end, closer))
}
