// A value list, `[a, b]`.

///|
/// Reads a value list starting at `s[start] == '['`. Returns the index after
/// its `]` and what it holds. Nested lists are kept on a stack of their own,
/// not on the call stack, so deep nesting cannot overflow it.
fn read_list(
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
) -> (Int32, Array[Inline]) raise ParseError {
  // The lists that are still open around the one being read.
  let outer : Array[Array[Inline]] = []
  let mut items : Array[Inline] = []
  let mut i = start + 1
  // Right after a `[`, a `]` may come instead of an item.
  let mut opened = true
  while true {
    while i < end && is_whitespace(s[i]) {
      i += 1
    }
    if !(opened && i < end && s[i] == ']') {
      if i < end && s[i] == '[' {
        // This list is one deeper than the `outer.length() + 1` it is in.
        if outer.length() + 1 >= MAX_NESTING {
          raise fail(
            TooNested,
            line,
            i,
            i + 1,
            "a value list more than \{MAX_NESTING} deep",
            help="a value list can be nested at most \{MAX_NESTING} deep",
          )
        }
        outer.push(items)
        items = []
        i += 1
        opened = true
        continue
      }
      if i < end && s[i] == '"' {
        let mut j = i + 1
        while j < end && s[j] != '"' {
          j += if s[j] == '\\' { 2 } else { 1 }
        }
        if j >= end {
          raise fail(
            UnclosedQuote,
            line,
            i,
            end,
            "a quote in a value list is not closed",
            help="close it with `\"`",
          )
        }
        items.push(Inline::Value(unescape(s, i + 1, j, line, false)))
        i = j + 1
      } else {
        let from = i
        while i < end && s[i] != ',' && s[i] != ']' {
          if s[i] == '[' {
            raise fail(
              ListBracket,
              line,
              i,
              i + 1,
              "`[` in an item of a value list",
              help="quote the item",
            )
          }
          i += 1
        }
        let mut to = i
        while to > from && is_whitespace(s[to - 1]) {
          to -= 1
        }
        if to == from {
          raise fail(
            ListEmptyItem,
            line,
            i,
            i + 1,
            "empty item in a value list",
            help="write `\"\"` for an empty string",
          )
        }
        items.push(Inline::Value(substring(s, from, to)))
      }
    }
    // After an item or an empty list: `,`, or a `]` for each list that ends here.
    while true {
      while i < end && is_whitespace(s[i]) {
        i += 1
      }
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
      if s[i] == ',' {
        i += 1
        opened = false
        break
      }
      if s[i] != ']' {
        let mut after = i
        while after < end && s[after] != ',' && s[after] != ']' {
          after += 1
        }
        while after > i + 1 && is_whitespace(s[after - 1]) {
          after -= 1
        }
        raise fail(
          ListJunk,
          line,
          i,
          after,
          "text after a quoted item or a nested list",
          help="only `,` or `]` can follow it",
        )
      }
      i += 1
      match outer.pop() {
        Some(parent) => {
          parent.push(Inline::InlineList(items))
          items = parent
        }
        None => return (i, items)
      }
    }
  }
  (i, items)
}
