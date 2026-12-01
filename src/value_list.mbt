// A value list, `[a, b]`.

///|
/// Reads a value list that starts at `s[start] == '['`. `depth` says how deep
/// it is nested: 1 for the outermost. Returns the index after its `]`, and
/// its items.
fn read_list(
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
) -> (Int32, Array[Inline]) raise ParseError {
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
  let items : Array[Inline] = []
  let mut i = skip_whitespace(s, start + 1, end)
  // `[]`: right after the `[`, a `]` may come instead of an item.
  if i < end && s[i] == ']' {
    return (i + 1, items)
  }
  while true {
    let (item, after) = read_list_item(s, i, end, line, depth)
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
      _ => {
        let mut junk = i
        while junk < end && s[junk] != ',' && s[junk] != ']' {
          junk += 1
        }
        while junk > i + 1 && is_whitespace(s[junk - 1]) {
          junk -= 1
        }
        raise fail(
          ListJunk,
          line,
          i,
          junk,
          "text after a quoted item or a nested list",
          help="only `,` or `]` can follow it",
        )
      }
    }
  }
  (i + 1, items)
}

///|
/// Reads one item of a value list, which starts at `s[at]`: a quoted value,
/// a nested value list, or a plain value. Returns it and the index after it.
fn read_list_item(
  s : StringView,
  at : Int32,
  end : Int32,
  line : Int32,
  depth : Int32,
) -> (Inline, Int32) raise ParseError {
  if at < end && s[at] == '[' {
    let (after, items) = read_list(s, at, end, line, depth + 1)
    return (InlineList(items), after)
  }
  if at < end && s[at] == '"' {
    // Up to the closing `"`. A `\` takes the next character with it.
    let mut close = at + 1
    while close < end && s[close] != '"' {
      close += if s[close] == '\\' { 2 } else { 1 }
    }
    if close >= end {
      raise fail(
        UnclosedQuote,
        line,
        at,
        end,
        "a quote in a value list is not closed",
        help="close it with `\"`",
      )
    }
    return (Value(unescape(s, at + 1, close, line, false)), close + 1)
  }
  // Plain: up to the next `,` or `]`, without the whitespace around it.
  let mut after = at
  while after < end && s[after] != ',' && s[after] != ']' {
    if s[after] == '[' {
      raise fail(
        ListBracket,
        line,
        after,
        after + 1,
        "`[` in an item of a value list",
        help="quote the item",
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
  (Value(substring(s, at, to)), after)
}

///|
/// The index of the first character at or after `from` that is not
/// whitespace, or `end`.
fn skip_whitespace(s : StringView, from : Int32, end : Int32) -> Int32 {
  let mut i = from
  while i < end && is_whitespace(s[i]) {
    i += 1
  }
  i
}
