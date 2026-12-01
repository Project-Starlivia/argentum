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
  mut value : String?
  mut block : Block?
  /// The inline list of an item, `- [a, b]`.
  mut nested : Array[NestedItem]?
  needs_block : Bool
  bang : Bool
  /// Written with an inline list, so nothing can come below it.
  mut value_list : Bool
}

///|
/// A multi-line quoted value that is still open.
priv struct Open {
  frame : Frame
  lines : Array[String]
}

///|
/// What a node line says, before its value is read.
priv struct Form {
  /// Written with `- `.
  item : Bool
  name : String?
  /// Where the value starts in the line, if there is one.
  value : Int32?
  bang : Bool
}

///|
fn error(code : ErrorCode, line : Int32, message : String) -> ParseError {
  ParseError(code~, line~, message~)
}

///|
/// Reads a file given as UTF-8 bytes.
pub fn parse(input : Bytes) -> Block raise ParseError {
  parse_lines(decode_bytes(input))
}

///|
/// Reads a file given as a string.
pub fn parse_string(input : String) -> Block raise ParseError {
  parse_lines(decode_string(input))
}

///|
fn parse_lines(lines : Array[Array[Int32]]) -> Block raise ParseError {
  let root : Frame = {
    item: false,
    name: None,
    line: 0,
    depth: -1,
    value: None,
    block: None,
    nested: None,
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
        raise error(
          UnclosedQuote,
          line,
          "the multi-line value is not closed; its lines need \{start} tab(s), and it ends with a line of only `\"`",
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
      raise error(Space, line, "indentation must be tabs")
    }
    // The top of the stack is the previous node.
    if depth > stack[stack.length() - 1].depth + 1 {
      raise error(
        TooDeep,
        line,
        "a node can be at most one tab deeper than the previous node",
      )
    }

    let form = read_form(s, depth, end, line)

    while stack[stack.length() - 1].depth >= depth {
      close(stack)
    }
    let parent = stack[stack.length() - 1]
    if parent.bang {
      raise error(AfterBang, line, "`name!` cannot have children")
    }
    if parent.value_list {
      raise error(
        ChildOfList,
        line,
        "a node with a value list cannot have other children",
      )
    }
    // The parent learns which kind of block it has. The line itself joins
    // it when it is closed.
    match (parent.block, form.item) {
      (None, true) => parent.block = Some(List([]))
      (None, false) => parent.block = Some(Named([]))
      (Some(List(_)), true) | (Some(Named(_)), false) => ()
      _ =>
        raise error(Mixed, line, "list items and named nodes cannot be mixed")
    }
    let frame : Frame = {
      item: form.item,
      name: form.name,
      line,
      depth,
      value: None,
      block: None,
      nested: None,
      needs_block: form.value is None && !form.bang,
      bang: form.bang,
      value_list: false,
    }
    stack.push(frame)

    guard form.value is Some(start) else { continue }
    let first = s[start]
    let last = s[end - 1]
    if first == 0x22 && end - start == 1 {
      open = Some({ frame, lines: [], })
    } else if first == 0x22 && last == 0x22 {
      frame.value = Some(unescape(s, start + 1, end - 1, line, true))
    } else if first == 0x5B && last == 0x5D {
      let (after, list) = read_list(s, start, end, line)
      if after != end {
        raise error(
          ListBracket,
          line,
          "unquoted `[` or `]` in a value list; quote the text",
        )
      }
      frame.value_list = true
      if form.name is None {
        // `- [a, b]`: the item is the list.
        frame.nested = Some(list)
      } else {
        // `name: [a, b]`: the same block as a list on separate lines.
        let items : Array[ListItem] = []
        for inline in list {
          items.push(
            match inline {
              Value(value) => ListItem::Unnamed(value, block=None, line~)
              Nested(inner) => ListItem::Nested(inner, line~)
            },
          )
        }
        frame.block = Some(List(items))
      }
    } else {
      frame.value = Some(text_of(s, start, end))
    }
  }

  if open is Some(quote) {
    raise error(
      UnclosedQuote,
      quote.frame.line,
      "the multi-line value is not closed; it ends with a line of only `\"`",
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
    raise error(
      NoChildren,
      frame.line,
      "`name:` needs children; write `name!` if there is nothing",
    )
  }
  let { value, block, line, .. } = frame
  let named : Named? = match (frame.name, value, block) {
    (None, _, _) => None
    (Some(name), Some(value), _) => Some(Pair(name~, value~, block~, line~))
    (Some(name), None, Some(block)) => Some(Group(name~, block~, line~))
    (Some(name), None, None) => Some(Flag(name~, line~))
  }
  // The parent learned which kind of block it has when this frame was
  // opened, and an item without a name always has a value or an inline list.
  match (stack[stack.length() - 1].block, frame.item, named) {
    (Some(Named(lines)), false, Some(named)) => lines.push(named)
    (Some(List(items)), true, Some(named)) => items.push(ListItem::Named(named))
    (Some(List(items)), true, None) =>
      match (frame.nested, value) {
        (Some(list), _) => items.push(ListItem::Nested(list, line~))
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
      raise error(
        BadChar,
        line,
        "control character U+\{hex(c, 4)}; write it as \\u{\{hex(c, 1)}} inside quotes",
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
/// Reads the part of a node line before its value.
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
      raise error(EmptyItem, line, "a list item needs a value after `- `")
    }
    if s[start + 1] != 0x20 {
      raise error(NoSpace, line, "`-` must be followed by a space")
    }
    let mut at = start + 2
    while is_whitespace(s[at]) {
      at += 1
    }
    if s[at] == 0x2D && (at + 1 == end || s[at + 1] == 0x20) {
      raise error(
        ItemInItem,
        line,
        "`- ` cannot follow `- `; write a list in a list as `- [a, b]`, and the text as `- \"- a\"`",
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
      if s[after] == 0x21 && after + 1 == end {
        return { item: true, name, value: None, bang: true, }
      }
      if s[after] == 0x3A && after + 1 == end {
        return { item: true, name, value: None, bang: false, }
      }
      if s[after] == 0x3A && s[after + 1] == 0x20 {
        let mut value = after + 2
        while is_whitespace(s[value]) {
          value += 1
        }
        return { item: true, name, value: Some(value), bang: false, }
      }
    }
    return { item: true, name: None, value: Some(at), bang: false, }
  }
  if !is_lower(s[start]) {
    raise error(
      NotANode,
      line,
      "expected `name: value`, `name:`, `name!`, or `- value`",
    )
  }
  let mut after = start + 1
  while after < end &&
        (is_lower(s[after]) || is_digit(s[after]) || s[after] == 0x2D) {
    after += 1
  }
  let name = Some(text_of(s, start, after))
  if after == end {
    raise error(NotANode, line, "expected `:` or `!` after the name")
  }
  if s[after] == 0x21 {
    if after + 1 != end {
      raise error(AfterBang, line, "nothing can follow `name!`")
    }
    return { item: false, name, value: None, bang: true, }
  }
  if s[after] != 0x3A {
    raise error(NotANode, line, "expected `:` or `!` after the name")
  }
  if after + 1 == end {
    return { item: false, name, value: None, bang: false, }
  }
  if s[after + 1] != 0x20 {
    raise error(NoSpace, line, "`:` must be followed by a space")
  }
  let mut value = after + 2
  while is_whitespace(s[value]) {
    value += 1
  }
  { item: false, name, value: Some(value), bang: false, }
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
      raise error(
        BareQuote,
        line,
        "a `\"` inside quotes must be written `\\\"`",
      )
    }
    if c != 0x5C {
      out.write_char(c.unsafe_to_char())
      continue
    }
    if i == end {
      if closing {
        raise error(UnclosedQuote, line, "the closing `\"` is escaped")
      }
      raise error(
        BadEscape,
        line,
        "nothing follows `\\`; write `\\\\` for a `\\`",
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
      let braces = i < end && s[i] == 0x7B && j < end && s[j] == 0x7D
      if !braces ||
        digits < 1 ||
        digits > 6 ||
        code > 0x10FFFF ||
        (code >= 0xD800 && code <= 0xDFFF) {
        raise error(
          BadEscape,
          line,
          "expected `\\u{…}` with a Unicode scalar value in 1 to 6 hex digits",
        )
      }
      out.write_char(code.unsafe_to_char())
      i = j + 1
    } else {
      raise error(
        BadEscape,
        line,
        "unknown escape `\\\{e.unsafe_to_char()}`; the escapes are \\\\ \\\" \\n \\t \\u{…}",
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
) -> (Int32, Array[NestedItem]) raise ParseError {
  // The lists that are still open around the one being read.
  let outer : Array[Array[NestedItem]] = []
  let mut items : Array[NestedItem] = []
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
          raise error(UnclosedQuote, line, "unclosed quote in a value list")
        }
        items.push(NestedItem::Value(unescape(s, i + 1, j, line, false)))
        i = j + 1
      } else {
        let from = i
        while i < end && s[i] != 0x2C && s[i] != 0x5D {
          if s[i] == 0x5B {
            raise error(
              ListBracket,
              line,
              "unquoted `[` in a value list item; quote the item",
            )
          }
          i += 1
        }
        let mut to = i
        while to > from && is_whitespace(s[to - 1]) {
          to -= 1
        }
        if to == from {
          raise error(
            ListEmptyItem,
            line,
            "empty item in a value list; write `\"\"` for an empty string",
          )
        }
        items.push(NestedItem::Value(text_of(s, from, to)))
      }
    }
    // After an item or an empty list: `,`, or a `]` for each list that ends here.
    while true {
      while i < end && is_whitespace(s[i]) {
        i += 1
      }
      if i >= end {
        raise error(ListBracket, line, "a value list is not closed")
      }
      if s[i] == 0x2C {
        i += 1
        opened = false
        break
      }
      if s[i] != 0x5D {
        raise error(
          ListJunk,
          line,
          "only `,` or `]` can follow a quoted item or a nested list",
        )
      }
      i += 1
      match outer.pop() {
        Some(parent) => {
          parent.push(NestedItem::Nested(items))
          items = parent
        }
        None => return (i, items)
      }
    }
  }
  (i, items)
}
