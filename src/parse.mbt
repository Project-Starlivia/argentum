///|
/// A named line or a list item that is still being read. It becomes a `Named`
/// or a `ListItem` once a line shows that nothing more belongs to it.
priv struct Frame {
  /// Written with `- `.
  item : Bool
  /// An item has a name when it is written `- name: value`, `- name:`, `- name!`.
  name : String?
  line : Int32
  depth : Int32
  /// Where the name and its `:` or `!` are in the line, to point at them.
  from : Int32
  to : Int32
  mut value : String?
  mut block : Block?
  /// The value list, `name: [a, b]` or `- [a, b]`.
  mut inline : Array[Inline]?
  needs_block : Bool
  bang : Bool
  /// Written with a value list, so nothing can come below it.
  mut value_list : Bool
}

///|
/// A multi-line quoted value that is still open.
priv struct Open {
  frame : Frame
  /// Where the opening `"` is in its line.
  at : Int32
  lines : Array[String]
}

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
/// An error that points at `s[start:end]` of a line.
fn fail(
  code : ErrorCode,
  line : Int32,
  start : Int32,
  end : Int32,
  message : String,
  help? : String,
) -> ParseError {
  let last = if end > start { end } else { start + 1 }
  ParseError({
    code,
    span: {
      start: { line, column: start + 1, },
      end: { line, column: last + 1, },
    },
    message,
    help,
  })
}

///|
/// Reads the text of a file.
///
/// Turning the bytes of a file into text is left to the caller: decode them as
/// UTF-8, and reject bytes that are not UTF-8 instead of replacing them.
/// A U+FEFF at the very start, the BOM, is ignored.
pub fn parse(input : String) -> Block raise ParseError {
  parse_lines(lines_of(input))
}

///|
fn parse_lines(lines : Array[Array[Int32]]) -> Block raise ParseError {
  let root : Frame = {
    item: false,
    name: None,
    line: 0,
    depth: -1,
    from: 0,
    to: 0,
    value: None,
    block: None,
    inline: None,
    needs_block: false,
    bang: false,
    value_list: false,
  }
  // The lines that can still get a block: the last one and its ancestors.
  let stack : Array[Frame] = [root]
  let mut open : Open? = None

  for index = 0; index < lines.length(); index = index + 1 {
    let line = index + 1
    let s = lines[index]
    let mut end = s.length()
    // The CR of a CRLF. The last line has no LF after it.
    if end > 0 && s[end - 1] == 0x0D && index < lines.length() - 1 {
      end -= 1
    }
    check_chars(s, end, line)
    while end > 0 && is_whitespace(s[end - 1]) {
      end -= 1
    }
    let mut depth = 0
    while depth < end && s[depth] == 0x09 {
      depth += 1
    }

    if open is Some(quote) {
      if end == 0 {
        quote.lines.push("")
        continue
      }
      let start = quote.frame.depth + 1
      if depth < start {
        raise fail(
          UnclosedQuote,
          line,
          depth,
          end,
          "the multi-line value is not closed",
          help="its lines are at least \{start} tab(s) deep, and it ends with a line of only `\"`",
        )
      }
      if end == start + 1 && s[start] == 0x22 {
        quote.frame.value = Some(quote.lines.join("\n"))
        open = None
        continue
      }
      quote.lines.push(unescape(s, start, end, line, false))
      continue
    }

    if end == 0 {
      continue
    }
    if s[depth] == 0x23 {
      continue
    }
    if s[depth] == 0x20 {
      let mut after = depth
      while after < end && s[after] == 0x20 {
        after += 1
      }
      raise fail(
        Space,
        line,
        depth,
        after,
        "a space in the indentation",
        help="indent with tabs",
      )
    }
    // The top of the stack is the line before this one.
    let allowed = stack[stack.length() - 1].depth + 1
    if depth > allowed {
      raise fail(
        TooDeep,
        line,
        allowed,
        depth,
        "\{depth - allowed} tab(s) too deep",
        help="a line can be at most one tab deeper than the line before it",
      )
    }

    let form = read_form(s, depth, end, line)

    while stack[stack.length() - 1].depth >= depth {
      close(stack)
    }
    let parent = stack[stack.length() - 1]
    if parent.bang {
      raise fail(
        AfterBang,
        line,
        depth,
        end,
        "a line below `name!`",
        help="`name!` has nothing below it; write `name:` to put lines below",
      )
    }
    if parent.value_list {
      raise fail(
        ChildOfList,
        line,
        depth,
        end,
        "a line below a value list",
        help="a line written with a value list has nothing below it",
      )
    }
    // The parent learns which kind of block it has. The line itself joins
    // it when it is closed.
    match (parent.block, form.item) {
      (None, true) => parent.block = Some(List([]))
      (None, false) => parent.block = Some(Named([]))
      (Some(List(_)), true) | (Some(Named(_)), false) => ()
      _ =>
        raise fail(
          Mixed,
          line,
          depth,
          end,
          if form.item {
            "a list item among lines without `- `"
          } else {
            "a line without `- ` among list items"
          },
          help="the lines of one block all start with `- `, or none does",
        )
    }
    let frame : Frame = {
      item: form.item,
      name: form.name,
      line,
      depth,
      from: form.from,
      to: form.to,
      value: None,
      block: None,
      inline: None,
      needs_block: form.value is None && !form.bang,
      bang: form.bang,
      value_list: false,
    }
    stack.push(frame)

    guard form.value is Some(start) else { continue }
    let first = s[start]
    let last = s[end - 1]
    if first == 0x22 && end - start == 1 {
      open = Some({ frame, at: start, lines: [], })
    } else if first == 0x22 && last == 0x22 {
      frame.value = Some(unescape(s, start + 1, end - 1, line, true))
    } else if first == 0x5B && last == 0x5D {
      let (after, list) = read_list(s, start, end, line)
      if after != end {
        let mut rest = after
        while is_whitespace(s[rest]) {
          rest += 1
        }
        raise fail(
          ListBracket,
          line,
          rest,
          end,
          "text after the value list",
          help="quote the value if it is not a list",
        )
      }
      frame.value_list = true
      frame.inline = Some(list)
    } else {
      frame.value = Some(text_of(s, start, end))
    }
  }

  if open is Some(quote) {
    raise fail(
      UnclosedQuote,
      quote.frame.line,
      quote.at,
      quote.at + 1,
      "the multi-line value is not closed",
      help="close it with a line of only `\"`, one tab deeper than this line",
    )
  }
  while stack.length() > 1 {
    close(stack)
  }
  match root.block {
    None => Named([])
    Some(block) => block
  }
}

///|
/// Takes the last frame off the stack and gives it to its parent, finished.
fn close(stack : Array[Frame]) -> Unit raise ParseError {
  let frame = stack.unsafe_pop()
  if frame.needs_block && frame.block is None {
    let name = frame.name.unwrap_or("name")
    raise fail(
      NoChildren,
      frame.line,
      frame.from,
      frame.to,
      "`\{name}:` has nothing below it",
      help="write `\{name}!` if there is nothing",
    )
  }
  let { value, block, line, .. } = frame
  let named : Named? = match (frame.name, frame.inline, value, block) {
    (None, _, _, _) => None
    (Some(name), Some(items), _, _) => Some(InlineList(name~, items~, line~))
    (Some(name), None, Some(value), _) =>
      Some(Pair(name~, value~, block~, line~))
    (Some(name), None, None, Some(block)) => Some(Section(name~, block~, line~))
    (Some(name), None, None, None) => Some(Flag(name~, line~))
  }
  // The parent learned which kind of block it has when this frame was
  // opened, and an item without a name always has a value or a value list.
  match (stack[stack.length() - 1].block, frame.item, named) {
    (Some(Named(lines)), false, Some(named)) => lines.push(named)
    (Some(List(items)), true, Some(named)) => items.push(ListItem::Named(named))
    (Some(List(items)), true, None) =>
      match (frame.inline, value) {
        (Some(list), _) => items.push(ListItem::InlineList(list, line~))
        (None, Some(value)) =>
          items.push(ListItem::Unnamed(value, block~, line~))
        (None, None) => abort("an item without a value")
      }
    _ => abort("a frame that does not fit its parent")
  }
}

///|
fn is_whitespace(c : Int32) -> Bool {
  c == 0x20 || c == 0x09
}

///|
fn check_chars(
  s : Array[Int32],
  end : Int32,
  line : Int32,
) -> Unit raise ParseError {
  for i = 0; i < end; i = i + 1 {
    let c = s[i]
    if (c < 0x20 && c != 0x09) || c == 0x7F {
      raise fail(
        BadChar,
        line,
        i,
        i + 1,
        "control character U+\{hex(c, 4)}",
        help="write it as `\\u{\{hex(c, 1)}}` inside quotes",
      )
    }
    // A string can hold half of a surrogate pair, which is not a character.
    if is_surrogate(c) {
      raise fail(
        BadChar,
        line,
        i,
        i + 1,
        "half of a surrogate pair, U+\{hex(c, 4)}",
      )
    }
  }
}

///|
/// Upper-case hex, at least `width` digits.
fn hex(value : Int32, width : Int32) -> String {
  let digits = "0123456789ABCDEF"
  let out : Array[Char] = []
  let mut rest = value
  while rest > 0 || out.length() < width {
    out.push(digits.at(rest % 16).to_int().unsafe_to_char())
    rest = rest / 16
  }
  out.rev_in_place()
  String::from_array(out)
}

///|
fn is_lower(c : Int32) -> Bool {
  c >= 0x61 && c <= 0x7A
}

///|
fn is_digit(c : Int32) -> Bool {
  c >= 0x30 && c <= 0x39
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

///|
/// Reads the inside of quotes. `closing` says a `"` follows `s[end - 1]`.
fn unescape(
  s : Array[Int32],
  start : Int32,
  end : Int32,
  line : Int32,
  closing : Bool,
) -> String raise ParseError {
  let out = StringBuilder()
  let mut i = start
  while i < end {
    let c = s[i]
    i += 1
    if c == 0x22 {
      raise fail(
        BareQuote,
        line,
        i - 1,
        i,
        "`\"` inside quotes",
        help="write `\\\"`",
      )
    }
    if c != 0x5C {
      out.write_char(c.unsafe_to_char())
      continue
    }
    let slash = i - 1
    if i == end {
      if closing {
        raise fail(
          UnclosedQuote,
          line,
          slash,
          end + 1,
          "the closing `\"` is escaped",
          help="write `\\\\` for a `\\` at the end",
        )
      }
      raise fail(
        BadEscape,
        line,
        slash,
        end,
        "nothing after `\\`",
        help="write `\\\\` for a `\\`",
      )
    }
    let e = s[i]
    i += 1
    if e == 0x5C || e == 0x22 {
      out.write_char(e.unsafe_to_char())
    } else if e == 0x6E {
      out.write_char('\n')
    } else if e == 0x74 {
      out.write_char('\t')
    } else if e == 0x75 {
      // \u{…} with 1 to 6 hex digits
      let mut code = 0
      let mut digits = 0
      let mut j = i + 1
      while j < end && digits < 7 && hex_value(s[j]) >= 0 {
        code = code * 16 + hex_value(s[j])
        digits += 1
        j += 1
      }
      let opened = i < end && s[i] == 0x7B
      let braces = opened && j < end && s[j] == 0x7D
      if !braces ||
        digits < 1 ||
        digits > 6 ||
        code > 0x10FFFF ||
        (code >= 0xD800 && code <= 0xDFFF) {
        // As much of the escape as was written.
        let upto = if braces { j + 1 } else if opened { j } else { i }
        raise fail(
          BadEscape,
          line,
          slash,
          upto,
          "not a `\\u{…}` escape",
          help="write 1 to 6 hex digits of a Unicode scalar value, as in `\\u{1F600}`",
        )
      }
      out.write_char(code.unsafe_to_char())
      i = j + 1
    } else {
      raise fail(
        BadEscape,
        line,
        slash,
        i,
        "unknown escape `\\\{e.unsafe_to_char()}`",
        help="the escapes are `\\\\`, `\\\"`, `\\n`, `\\t`, and `\\u{…}`",
      )
    }
  }
  out.to_string()
}

///|
fn hex_value(c : Int32) -> Int32 {
  if is_digit(c) {
    c - 0x30
  } else if c >= 0x61 && c <= 0x66 {
    c - 0x61 + 10
  } else if c >= 0x41 && c <= 0x46 {
    c - 0x41 + 10
  } else {
    -1
  }
}

///|
/// Reads a value list starting at `s[start] == '['`. Returns the index after
/// its `]` and what it holds. Nested lists are kept on a stack of their own,
/// not on the call stack, so deep nesting cannot overflow it.
fn read_list(
  s : Array[Int32],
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
    if !(opened && i < end && s[i] == 0x5D) {
      if i < end && s[i] == 0x5B {
        outer.push(items)
        items = []
        i += 1
        opened = true
        continue
      }
      if i < end && s[i] == 0x22 {
        let mut j = i + 1
        while j < end && s[j] != 0x22 {
          j += if s[j] == 0x5C { 2 } else { 1 }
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
        while i < end && s[i] != 0x2C && s[i] != 0x5D {
          if s[i] == 0x5B {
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
        items.push(Inline::Value(text_of(s, from, to)))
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
      if s[i] == 0x2C {
        i += 1
        opened = false
        break
      }
      if s[i] != 0x5D {
        let mut after = i
        while after < end && s[after] != 0x2C && s[after] != 0x5D {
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
