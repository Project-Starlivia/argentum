///|
/// Writes a tree as `.ag` text. Reading the text back gives the same tree,
/// except for the line numbers. A tree that no text reads back as is an error:
///
/// - a name that is not a name, a list item with a name, a named node without one
/// - `Named([])` anywhere but the top level; `Absent` or `List([])` at the top level
/// - an empty list under a node or an item that has a value
/// - a list item without a value, unless it is a list of plain values and such lists
/// - a value with a lone surrogate
pub fn write(root : Children) -> String raise WriteError {
  let out = StringBuilder()
  match root {
    Named(nodes) =>
      for node in nodes {
        write_node(out, node, 0, true)
      }
    List(items) => {
      if items.is_empty() {
        raise WriteError("the top level cannot be an empty list")
      }
      for item in items {
        write_node(out, item, 0, false)
      }
    }
    Absent =>
      raise WriteError(
        "the top level is named nodes or a list; an empty file is `Named([])`",
      )
  }
  out.to_string()
}

///|
fn write_node(
  out : StringBuilder,
  node : Node,
  depth : Int32,
  named : Bool,
) -> Unit raise WriteError {
  indent(out, depth)
  match (node.name, named) {
    (Some(name), true) => {
      check_name(name)
      out.write_string(name)
    }
    (None, false) => out.write_char('-')
    (Some(name), false) => raise WriteError("list item with a name: `\{name}`")
    (None, true) => raise WriteError("named node without a name")
  }
  match (node.value, node.children) {
    (Some(value), children) => {
      out.write_string(if named { ": " } else { " " })
      write_value(out, value, depth)
      out.write_char('\n')
      match children {
        Absent => ()
        Named(nodes) => write_children(out, nodes, depth + 1, true)
        List(items) => write_children(out, items, depth + 1, false)
      }
    }
    (None, List(items)) =>
      if named && !items.is_empty() {
        out.write_string(":\n")
        write_children(out, items, depth + 1, false)
      } else {
        // `name: []`, and `- [a, b]`: an item has to have something after `- `.
        out.write_string(if named { ": " } else { " " })
        write_value_list(out, items)
        out.write_char('\n')
      }
    (None, Named(nodes)) => {
      if !named {
        raise WriteError(
          "a list item without a value cannot have named children",
        )
      }
      out.write_string(":\n")
      write_children(out, nodes, depth + 1, true)
    }
    (None, Absent) => {
      if !named {
        raise WriteError("a list item needs a value")
      }
      out.write_string("!\n")
    }
  }
}

///|
fn write_children(
  out : StringBuilder,
  nodes : Array[Node],
  depth : Int32,
  named : Bool,
) -> Unit raise WriteError {
  if nodes.is_empty() {
    raise WriteError(
      "children cannot be empty here; use `Absent`, or `List([])` under a named node without a value",
    )
  }
  for node in nodes {
    write_node(out, node, depth, named)
  }
}

///|
fn indent(out : StringBuilder, depth : Int32) -> Unit {
  for i = 0; i < depth; i = i + 1 {
    out.write_char('\t')
  }
}

///|
fn check_name(name : String) -> Unit raise WriteError {
  let n = name.length()
  let mut ok = n > 0 && is_lower(name.at(0).to_int())
  for i = 1; i < n; i = i + 1 {
    let c = name.at(i).to_int()
    ok = ok && (is_lower(c) || is_digit(c) || c == 0x2D)
  }
  if !ok {
    raise WriteError("not a name: `\{name.escape()}`")
  }
}

///|
fn value_scalars(value : String) -> Array[Int32] raise WriteError {
  match scalars(value) {
    Ok(s) => s
    Err(_) => raise WriteError("a value has a lone surrogate")
  }
}

///|
/// Writes the value of a node at `depth`, without the final line break.
fn write_value(
  out : StringBuilder,
  value : String,
  depth : Int32,
) -> Unit raise WriteError {
  let s = value_scalars(value)
  if !s.contains(0x0A) {
    if is_plain(s) {
      out.write_string(value)
    } else {
      out.write_char('"')
      write_escaped(out, s, 0, s.length(), false)
      out.write_char('"')
    }
    return
  }
  // Multi-line: a line of only `"`, the lines one tab deeper, a line of only `"`.
  out.write_string("\"\n")
  let mut start = 0
  for end = 0; end <= s.length(); end = end + 1 {
    if end < s.length() && s[end] != 0x0A {
      continue
    }
    if end > start {
      indent(out, depth + 1)
      write_escaped(out, s, start, end, true)
    }
    out.write_char('\n')
    start = end + 1
  }
  indent(out, depth + 1)
  out.write_char('"')
}

///|
/// Whether a one-line value reads back as itself without quotes.
fn is_plain(s : Array[Int32]) -> Bool {
  let n = s.length()
  if n == 0 || s[0] == 0x20 || s[n - 1] == 0x20 {
    return false
  }
  if (s[0] == 0x22 && s[n - 1] == 0x22) || (s[0] == 0x5B && s[n - 1] == 0x5D) {
    return false
  }
  for c in s {
    // A tab is allowed in the middle, but quoted it is visible as `\t`.
    if c < 0x20 || c == 0x7F {
      return false
    }
  }
  true
}

///|
/// Whether an item of a value list reads back as itself without quotes.
fn is_plain_item(s : Array[Int32]) -> Bool {
  if !is_plain(s) || s[0] == 0x22 {
    return false
  }
  for c in s {
    if c == 0x2C || c == 0x5B || c == 0x5D {
      return false
    }
  }
  true
}

///|
/// Writes `s[start:end]` as the inside of quotes. On a line of a multi-line
/// value, a final space is escaped too, because trailing whitespace is ignored.
fn write_escaped(
  out : StringBuilder,
  s : Array[Int32],
  start : Int32,
  end : Int32,
  value_line : Bool,
) -> Unit {
  for i = start; i < end; i = i + 1 {
    let c = s[i]
    if c == 0x5C {
      out.write_string("\\\\")
    } else if c == 0x22 {
      out.write_string("\\\"")
    } else if c == 0x0A {
      out.write_string("\\n")
    } else if c == 0x09 {
      out.write_string("\\t")
    } else if c < 0x20 || c == 0x7F || (c == 0x20 && value_line && i == end - 1) {
      out.write_string("\\u{\{hex(c, 1)}}")
    } else {
      out.write_char(c.unsafe_to_char())
    }
  }
}

///|
/// Writes items as a value list, `[a, "b c", [d]]`.
fn write_value_list(
  out : StringBuilder,
  items : Array[Node],
) -> Unit raise WriteError {
  out.write_char('[')
  for i = 0; i < items.length(); i = i + 1 {
    if i > 0 {
      out.write_string(", ")
    }
    let item = items[i]
    if item.name is Some(name) {
      raise WriteError("list item with a name: `\{name}`")
    }
    match (item.value, item.children) {
      (Some(value), Absent) => {
        let s = value_scalars(value)
        if is_plain_item(s) {
          out.write_string(value)
        } else {
          out.write_char('"')
          write_escaped(out, s, 0, s.length(), false)
          out.write_char('"')
        }
      }
      (None, List(inner)) => write_value_list(out, inner)
      (None, _) => raise WriteError("a list item needs a value")
      (Some(_), _) =>
        raise WriteError(
          "a list item without a value can only hold items that have no children",
        )
    }
  }
  out.write_char(']')
}
