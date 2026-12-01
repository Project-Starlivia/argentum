///|
/// Writes a tree as `.ag` text. Reading the text back gives the same tree,
/// except for the line numbers. What the types still allow but no text reads
/// back as is an error:
///
/// - a name that is not a name
/// - `List([])`: an empty list is written as the inline list `[]`
/// - `Named([])` anywhere but the top level
/// - a value with half of a surrogate pair
pub fn write(root : Block) -> String raise WriteError {
  let out = StringBuilder()
  match root {
    Named(lines) =>
      for named in lines {
        write_named(out, named, 0)
      }
    List(items) => {
      if items.is_empty() {
        raise WriteError("the top level cannot be an empty list")
      }
      for item in items {
        write_list_item(out, item, 0)
      }
    }
  }
  out.to_string()
}

///|
fn write_named(
  out : StringBuilder,
  named : Named,
  depth : Int32,
) -> Unit raise WriteError {
  indent(out, depth)
  write_named_line(out, named, depth)
}

///|
/// Writes a line with a name and what is below it. The indent, and the `- `
/// of a list item, are already written.
fn write_named_line(
  out : StringBuilder,
  named : Named,
  depth : Int32,
) -> Unit raise WriteError {
  check_name(named.name())
  out.write_string(named.name())
  match named {
    Pair(value~, block~, ..) => {
      out.write_string(": ")
      write_value(out, value, depth, false)
      out.write_char('\n')
      write_below(out, block, depth + 1)
    }
    Flag(..) => out.write_string("!\n")
    Section(block~, ..) => {
      out.write_string(":\n")
      write_below(out, Some(block), depth + 1)
    }
    InlineList(items~, ..) => {
      out.write_string(": ")
      write_inline_list(out, items)
      out.write_char('\n')
    }
  }
}

///|
fn write_list_item(
  out : StringBuilder,
  item : ListItem,
  depth : Int32,
) -> Unit raise WriteError {
  indent(out, depth)
  out.write_string("- ")
  match item {
    Unnamed(value, block~, ..) => {
      write_value(out, value, depth, true)
      out.write_char('\n')
      write_below(out, block, depth + 1)
    }
    Named(named) => write_named_line(out, named, depth)
    InlineList(list, ..) => {
      write_inline_list(out, list)
      out.write_char('\n')
    }
  }
}

///|
/// Writes the block below a pair, a section, or an item, on lines of its own.
fn write_below(
  out : StringBuilder,
  block : Block?,
  depth : Int32,
) -> Unit raise WriteError {
  match block {
    None => ()
    Some(Named([])) =>
      raise WriteError("a block of named lines cannot be empty; use a flag")
    Some(List([])) =>
      raise WriteError(
        "a list on lines cannot be empty; an empty list is the inline list `[]`",
      )
    Some(Named(lines)) =>
      for named in lines {
        write_named(out, named, depth)
      }
    Some(List(items)) =>
      for item in items {
        write_list_item(out, item, depth)
      }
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
  let s = code_points(value)
  for c in s {
    if is_surrogate(c) {
      raise WriteError("a value has half of a surrogate pair")
    }
  }
  s
}

///|
/// Writes the value of a line at `depth`, without the final line break.
/// `after_dash` says it comes right after `- `, where a value that looks like
/// a line with a name, or like another `- `, has to be quoted.
fn write_value(
  out : StringBuilder,
  value : String,
  depth : Int32,
  after_dash : Bool,
) -> Unit raise WriteError {
  let s = value_scalars(value)
  if !s.contains(0x0A) {
    if is_plain(s) && !(after_dash && is_read_as_line(s)) {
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
/// Whether a one-line value, written after `- `, would be read as something
/// else: `name: value`, `name:`, `name!`, `- a`, or `-`.
fn is_read_as_line(s : Array[Int32]) -> Bool {
  let n = s.length()
  if s[0] == 0x2D {
    return n == 1 || s[1] == 0x20
  }
  if !is_lower(s[0]) {
    return false
  }
  let mut after = 1
  while after < n &&
        (is_lower(s[after]) || is_digit(s[after]) || s[after] == 0x2D) {
    after += 1
  }
  if after == n {
    return false
  }
  if after + 1 == n {
    return s[after] == 0x21 || s[after] == 0x3A
  }
  s[after] == 0x3A && s[after + 1] == 0x20
}

///|
/// Whether a value in an inline list reads back as itself without quotes.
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
/// Writes an inline list, `[a, "b c", [d]]`.
fn write_inline_list(
  out : StringBuilder,
  list : Array[Inline],
) -> Unit raise WriteError {
  out.write_char('[')
  for i = 0; i < list.length(); i = i + 1 {
    if i > 0 {
      out.write_string(", ")
    }
    match list[i] {
      Value(value) => {
        let s = value_scalars(value)
        if is_plain_item(s) {
          out.write_string(value)
        } else {
          out.write_char('"')
          write_escaped(out, s, 0, s.length(), false)
          out.write_char('"')
        }
      }
      InlineList(inner) => write_inline_list(out, inner)
    }
  }
  out.write_char(']')
}
