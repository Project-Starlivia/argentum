// Reading a text into a `FlatDocument`. It goes the way `parse` goes, step
// for step, and reads the lines and their parts with the same functions.
// Where `parse` returns an object, a node is added here.

///|
/// Reads the text of a file, as `parse` does, into a `FlatDocument`: the
/// same objects, and the same error for a text that is not well formed.
///
/// It is faster than `parse`, and the document takes less memory. The
/// document keeps `input`, and cannot be changed.
///
/// # Example
/// ```mbt check
/// test {
///   let document = @argentum.parse_flat("name: Argentum\ntags: [a, b]")
///   let names : Array[String] = []
///   for object in document.objects() {
///     names.push(object.name().to_owned())
///   }
///   assert_eq(names, ["name", "tags"])
///   let name = document.objects().head()
///   assert_eq(name.kind(), String)
///   assert_eq(name.string(), "Argentum")
///   let tags = document.objects().rest().head()
///   assert_eq(tags.objects().iter().count(), 2)
/// }
/// ```
pub fn parse_flat(input : String) -> FlatDocument raise ParseError {
  let lines = Lines(input)
  let document = FlatDocument::new(input)
  flat_objects(lines, 0, document)
  document
}

///|
/// Reads objects, for as long as the next line is `depth` tabs deep.
fn flat_objects(
  lines : Lines,
  depth : Int32,
  document : FlatDocument,
) -> Unit raise ParseError {
  while next_at(lines, depth) is Some(kind) {
    match kind {
      Object => {
        let l = lines.line
        flat_named(
          lines,
          l,
          read_name(l.text, l.depth, l.end, l.number, false),
          document,
        )
      }
      ListObject => {
        let l = lines.line
        flat_after_dash(lines, l, after_dash(l.text, l.depth, l.end), document)
      }
    }
  }
}

///|
/// Takes the line `l`, which is the next one, and reads what starts at
/// `l.text[at]` as what follows `- `.
fn flat_after_dash(
  lines : Lines,
  l : Line,
  at : Int32,
  document : FlatDocument,
) -> Unit raise ParseError {
  if may_be_object(l.text, at, l.end) {
    // The line number is only for the error, which is dropped.
    try read_name(l.text, at, l.end, 0, false) catch {
      _ => ()
    } noraise {
      name => return flat_named(lines, l, name, document)
    }
  }
  lines.take(l.depth)
  document.read_to = l.next
  let node = flat_value(lines, l, at, document, no_name)
  flat_objects(lines, l.depth + 1, document)
  document.end_node(node)
}

///|
/// Takes the line `l`, which `next_at` showed, and reads it as the object
/// with the name `name`, with what is nested in it.
fn flat_named(
  lines : Lines,
  l : Line,
  name : Name,
  document : FlatDocument,
) -> Unit raise ParseError {
  lines.take(l.depth)
  document.read_to = l.next
  let s = l.text
  let quoted = s.unsafe_get(name.from) == '"'
  let name_to = if quoted { 0 } else { name.plain_end(s) }
  let node_name = if quoted {
    document.quoted_name(name.text)
  } else {
    let base = s.start_offset()
    NodeName::plain(base + name.from, base + name_to)
  }
  match name.ending {
    Bang => {
      if next_at(lines, l.depth + 1) is Some(kind) {
        let nested = lines.line
        check_line(nested, kind)
        raise fail(LineBelowBang, nested.number, l.depth + 1, nested.end)
      }
      ignore(document.add(KIND_NULL, node_name, 0, 0))
    }
    Nested => {
      let node = document.add(KIND_OBJECTS, node_name, 0, 0)
      guard next_at(lines, l.depth + 1) is Some(_) else {
        raise fail(
          NothingNested(
            if quoted {
              name.text
            } else {
              substring(s, name.from, name_to)
            },
          ),
          l.number,
          name.from,
          name.to,
        )
      }
      flat_objects(lines, l.depth + 1, document)
      document.end_value(node)
      document.end_node(node)
    }
    Value => {
      let node = flat_value(lines, l, name.value, document, node_name)
      flat_objects(lines, l.depth + 1, document)
      document.end_node(node)
    }
  }
}

///|
/// Reads the value that starts at `l.text[start]` and goes to the end of the
/// line, as the value of a node with the name `name`, and returns where the
/// node starts.
fn flat_value(
  lines : Lines,
  l : Line,
  start : Int32,
  document : FlatDocument,
  name : NodeName,
) -> Int32 raise ParseError {
  let s = l.text
  let base = s.start_offset()
  match line_value_form(s, start, l.end) {
    MultilineOpen => document.add_copied(name, read_multiline(lines, l, start))
    BracketsOpen => {
      let node = document.add(KIND_OBJECTS, name, 0, 0)
      flat_brackets(lines, l, start, document)
      document.end_value(node)
      node
    }
    Quoted =>
      // Without a `\` or a `"` in between, it is read as it is written.
      if l.marks == 2 || escape_or_quote(s, start + 1, l.end - 1) == l.end - 1 {
        document.add(KIND_STRING, name, base + start + 1, base + l.end - 1)
      } else {
        document.add_copied(
          name,
          unescape(s, start + 1, l.end - 1, l.number, true),
        )
      }
    Plain =>
      document.add(
        plain_kind(s.unsafe_view(start~, end=l.end)),
        name,
        base + start,
        base + l.end,
      )
    Inline => {
      let node = document.add(KIND_OBJECTS, name, 0, 0)
      let inside = Inside::{ s, end: l.end, line: l.number, at: start, }
      flat_inline(inside, 1, document)
      check_inline_ends_line(s, start, inside.at, l.end, l.number)
      document.end_value(node)
      node
    }
  }
}

///|
/// Reads the lines in the brackets that the line `opener` opens at `at`, up
/// to the line that closes them, as `read_brackets` does.
fn flat_brackets(
  lines : Lines,
  opener : Line,
  at : Int32,
  document : FlatDocument,
) -> Unit raise ParseError {
  let list = opener.text.unsafe_get(at) == '['
  let closer : UInt16 = if list { ']' } else { '}' }
  let depth = opener.depth + 1
  while true {
    guard lines.peek() else {
      raise fail(BracketsNotClosed(list), opener.number, at, at + 1)
    }
    let l = lines.line
    l.check_indent(lines.last_depth + 1)
    if l.depth < depth {
      raise fail(BracketsNotClosed(list), l.number, l.depth, l.end)
    }
    if l.end == l.depth + 1 && l.text.unsafe_get(l.depth) == closer {
      lines.take(opener.depth)
      break
    }
    if list {
      flat_after_dash(lines, l, l.depth, document)
    } else {
      match read_kind(l.text, l.depth, l.end, l.number) {
        Object =>
          flat_named(
            lines,
            l,
            read_name(l.text, l.depth, l.end, l.number, false),
            document,
          )
        ListObject => raise fail(ListObjectInBraces, l.number, l.depth, l.end)
      }
    }
  }
}

///|
/// Reads what is in the brackets that open at `inside.at`, up to after the
/// closing bracket, as `read_inline` does.
fn flat_inline(
  inside : Inside,
  depth : Int32,
  document : FlatDocument,
) -> Unit raise ParseError {
  let { s, end, line, at: start, } = inside
  check_inline_depth(s, start, line, depth)
  inside.at = skip_whitespace(s, start + 1, end)
  let list = s[start] == '['
  let closer : UInt16 = if list { ']' } else { '}' }
  // `[]` and `{}`: right after the opening bracket, the closing one may come.
  if inside.at < end && s[inside.at] == closer {
    inside.at += 1
    return
  }
  while true {
    if list {
      flat_inline_list_object(inside, depth, document)
    } else {
      flat_inline_pair(inside, depth, document)
    }
    let next = read_inline_next(s, start, inside.at, end, line, closer)
    inside.at = next.at
    if next.closed {
      break
    }
  }
}

///|
/// Reads one list object inside `[…]`, which starts at `inside.at`, up to
/// after it.
fn flat_inline_list_object(
  inside : Inside,
  depth : Int32,
  document : FlatDocument,
) -> Unit raise ParseError {
  let { s, end, line, at, } = inside
  let base = s.start_offset()
  let head = read_inline_list_head(s, at, end, line, false)
  match head.form {
    Named | NamedNull => {
      let name = if s.unsafe_get(at) == '"' {
        document.quoted_name(head.name)
      } else {
        NodeName::plain(base + at, base + plain_name_before(s, at, head.at))
      }
      inside.at = head.at
      if head.form is Named {
        flat_inline_value(inside, depth, ']', document, name)
      } else {
        ignore(document.add(KIND_NULL, name, 0, 0))
      }
    }
    Plain => {
      inside.at = head.at
      ignore(
        document.add(
          plain_kind(s.unsafe_view(start=at, end=head.to)),
          no_name,
          base + at,
          base + head.to,
        ),
      )
    }
    Quoted => {
      inside.at = head.at
      flat_quoted(s, at + 1, head.to, line, document, no_name)
    }
    Unread => flat_inline_value(inside, depth, ']', document, no_name)
  }
}

///|
/// Reads one pair inside `{…}`, which starts at `inside.at`, up to after it.
fn flat_inline_pair(
  inside : Inside,
  depth : Int32,
  document : FlatDocument,
) -> Unit raise ParseError {
  let { s, end, line, at: from, } = inside
  let pair = read_pair_name(s, from, end, line, false)
  let name = if s.unsafe_get(from) == '"' {
    document.quoted_name(pair.text)
  } else {
    let base = s.start_offset()
    NodeName::plain(base + from, base + plain_name_before(s, from, pair.at))
  }
  inside.at = pair.at
  match pair.ending {
    Bang => ignore(document.add(KIND_NULL, name, 0, 0))
    Value => flat_inline_value(inside, depth, '}', document, name)
  }
}

///|
/// Reads one value inside brackets, which starts at `inside.at`, up to after
/// it, as the value of a node with the name `name`.
fn flat_inline_value(
  inside : Inside,
  depth : Int32,
  closer : UInt16,
  document : FlatDocument,
  name : NodeName,
) -> Unit raise ParseError {
  let { s, end, line, at, } = inside
  let { form, to, after, } = inline_value_form(s, at, end, line, closer)
  match form {
    Quoted => {
      inside.at = after
      flat_quoted(s, at + 1, to, line, document, name)
    }
    Inline => {
      let node = document.add(KIND_OBJECTS, name, 0, 0)
      flat_inline(inside, depth + 1, document)
      document.end_value(node)
      document.end_node(node)
    }
    Plain => {
      inside.at = after
      let base = s.start_offset()
      ignore(
        document.add(
          plain_kind(s.unsafe_view(start=at, end=to)),
          name,
          base + at,
          base + to,
        ),
      )
    }
  }
}

///|
/// Adds a node for the inside of quotes, `s[start:end]`, with the name
/// `name`.
fn flat_quoted(
  s : StringView,
  start : Int32,
  end : Int32,
  line : Int32,
  document : FlatDocument,
  name : NodeName,
) -> Unit raise ParseError {
  // Without a `\` or a `"`, it is read as it is written: nearly always.
  if escape_or_quote(s, start, end) == end {
    let base = s.start_offset()
    ignore(document.add(KIND_STRING, name, base + start, base + end))
  } else {
    ignore(document.add_copied(name, unescape(s, start, end, line, true)))
  }
}
