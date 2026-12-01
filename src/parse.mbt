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
/// Reads the text of a file.
///
/// Turning the bytes of a file into text is left to the caller: decode them as
/// UTF-8, and reject bytes that are not UTF-8 instead of replacing them.
/// A U+FEFF at the very start, the BOM, is ignored.
pub fn parse(input : String) -> Block raise ParseError {
  parse_lines(lines_of(input))
}

///|
fn parse_lines(lines : Array[StringView]) -> Block raise ParseError {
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

  for i, s in lines {
    let line = i + 1
    check_chars(s, line)
    let end = content_end(s)
    let depth = leading_tabs(s, end)

    // A line is one of four things, tried in this order (SPEC, Classifying
    // lines). The order matters: inside a multi-line value, a blank line and
    // a line that starts with `#` are lines of the value.

    // 1. A multi-line value is open: a line of it, or the line that closes it.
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
      if end == start + 1 && s[start] == '"' {
        quote.frame.value = Some(quote.lines.join("\n"))
        open = None
        continue
      }
      quote.lines.push(unescape(s, start, end, line, false))
      continue
    }

    // 2. A blank line.
    if end == 0 {
      continue
    }
    // 3. A comment.
    if s[depth] == '#' {
      continue
    }
    // 4. A line with a name, or a list item.
    if s[depth] == ' ' {
      let mut after = depth
      while after < end && s[after] == ' ' {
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
    if first == '"' && end - start == 1 {
      open = Some({ frame, at: start, lines: [], })
    } else if first == '"' && last == '"' {
      frame.value = Some(unescape(s, start + 1, end - 1, line, true))
    } else if first == '[' && last == ']' {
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
