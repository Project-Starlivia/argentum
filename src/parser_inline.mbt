// The values written with brackets: a value list, `[a, b]`, and inline
// nodes, `{x: 1, y: 2}`.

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
    let (after, items) = read_list(s, start, end, line, depth)
    (Inline::List(items), after)
  } else {
    let (after, pairs) = read_nodes(s, start, end, line, depth)
    (Inline::Object(pairs), after)
  }
}

///|
/// Reads a value list that starts at `s[start] == '['`. Returns the index
/// after its `]`, and its items.
fn read_list(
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
      "a value list more than \{MAX_NESTING} deep",
      help="a value list can be nested at most \{MAX_NESTING} deep",
    )
  }
  let items : Array[Value] = []
  let mut i = skip_whitespace(s, start + 1, end)
  // `[]`: right after the `[`, a `]` may come instead of an item.
  if i < end && s[i] == ']' {
    return (i + 1, items)
  }
  while true {
    let (item, after) = read_inline_value(s, i, end, line, depth, ']')
    items.push(item)
    // After an item: `,` and another item, or the `]` that ends the list.
    i = skip_whitespace(s, after, end)
    if i >= end {
      raise fail(
        ListBracket,
        line,
        start,
        end,
        "the value list is not closed",
        help="add `]`, or quote the value if it is not a list",
      )
    }
    match s[i] {
      ',' => i = skip_whitespace(s, i + 1, end)
      ']' => break
      _ =>
        raise fail(
          ListJunk,
          line,
          i,
          junk_end(s, i, end, ']'),
          "text after a quoted item or a nested list",
          help="only `,` or `]` can follow it",
        )
    }
  }
  (i + 1, items)
}

///|
/// Reads inline nodes that start at `s[start] == '{'`. Returns the index
/// after their `}`, and the pairs.
fn read_nodes(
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
      "inline nodes more than \{MAX_NESTING} deep",
      help="values in brackets can be nested at most \{MAX_NESTING} deep",
    )
  }
  let pairs : Array[InlinePair] = []
  let mut i = skip_whitespace(s, start + 1, end)
  // `{}`: right after the `{`, a `}` may come instead of an item.
  if i < end && s[i] == '}' {
    return (i + 1, pairs)
  }
  while true {
    if i >= end || s[i] == ',' || s[i] == '}' {
      // Past the end, the inline nodes are not closed: that is said below.
      if i < end {
        raise fail(
          ListEmptyItem,
          line,
          i,
          i + 1,
          "empty item in inline nodes",
          help="write `name: value` or `name!` between the `,`",
        )
      }
    } else {
      let { text: name, ending, } = read_inline_name(s, i, end, line)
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
    // After an item: `,` and another item, or the `}` that ends them.
    i = skip_whitespace(s, i, end)
    if i >= end {
      raise fail(
        ListBracket,
        line,
        start,
        end,
        "the inline nodes are not closed",
        help="add `}`, or quote the value if it is not inline nodes",
      )
    }
    match s[i] {
      ',' => i = skip_whitespace(s, i + 1, end)
      '}' => break
      _ =>
        raise fail(
          ListJunk,
          line,
          i,
          junk_end(s, i, end, '}'),
          "text after a quoted value, a value list, or inline nodes",
          help="only `,` or `}` can follow it",
        )
    }
  }
  (i + 1, pairs)
}

///|
/// Reads one value inside brackets, which starts at `s[at]`: a quoted value,
/// a value list, inline nodes, or a plain value. `closer` is the bracket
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
  if at < end && (s[at] == '[' || s[at] == '{') {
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
          "a quote in a value list is not closed"
        } else {
          "a quote in inline nodes is not closed"
        },
        help="close it with `\"`",
      )
    }
    return (Raw(String(unescape(s, at + 1, close, line, false))), close + 1)
  }
  // Plain: up to the next `,` or the closing bracket, without the
  // whitespace around it.
  let mut after = at
  while after < end && s[after] != ',' && s[after] != closer {
    let c = s[after]
    if c == '[' || c == ']' || c == '{' || c == '}' {
      raise fail(
        ListBracket,
        line,
        after,
        after + 1,
        if closer == ']' {
          "`\{substring(s, after, after + 1)}` in an item of a value list"
        } else {
          "`\{substring(s, after, after + 1)}` in a value inside `{…}`"
        },
        help=if closer == ']' { "quote the item" } else { "quote the value" },
      )
    }
    after += 1
  }
  let mut to = after
  while to > at && is_whitespace(s[to - 1]) {
    to -= 1
  }
  if to == at {
    raise fail(
      ListEmptyItem,
      line,
      after,
      after + 1,
      "empty item in a value list",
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
  let mut to = from
  while to < end && s[to] != ',' && s[to] != closer {
    to += 1
  }
  while to > from + 1 && is_whitespace(s[to - 1]) {
    to -= 1
  }
  to
}
