///|
/// Writes the blocks of a file as `.ag` text, with a blank line between
/// them. Reading the text back gives the same blocks, except for the line
/// numbers and for what the types allow but no text reads back as:
///
/// - an empty block, `Named([])` or `List([])`, is written like no block.
///   `name:` with an empty block is written as `name!`
/// - two blocks of the same kind in a row at the top level are read back
///   as one
///
/// What cannot be written at all is an error: a name or a value with half
/// of a surrogate pair.
pub fn write(file : Array[Block]) -> String raise WriteError {
  let out = StringBuilder()
  let mut first = true
  for block in file {
    if block is (Named([]) | List([])) {
      continue
    }
    if !first {
      out.write_char('\n')
    }
    first = false
    write_below(out, Some(block), 0)
  }
  out.to_string()
}

///|
/// Writes the block below a line, on lines of its own.
/// An empty block has no lines.
fn write_below(
  out : StringBuilder,
  block : Block?,
  depth : Int32,
) -> Unit raise WriteError {
  match block {
    None => ()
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
  write_name(out, named.name())
  match named {
    Value(value~, ..) => {
      out.write_string(": ")
      write_value(out, value, depth, false)
      out.write_char('\n')
    }
    ValueBlock(value~, block~, ..) => {
      out.write_string(": ")
      write_value(out, value, depth, false)
      out.write_char('\n')
      write_below(out, Some(block), depth + 1)
    }
    // With an empty block, only the name is left.
    Flag(..) | Block(block=Named([]) | List([]), ..) => out.write_string("!\n")
    Block(block~, ..) => {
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
fn indent(out : StringBuilder, depth : Int32) -> Unit {
  for _ in 0..<depth {
    out.write_char('\t')
  }
}

///|
/// Writes a name: as it is if it reads back as itself, and in quotes
/// otherwise.
fn write_name(out : StringBuilder, name : String) -> Unit raise WriteError {
  check_pairs(name, "name")
  if is_plain_name(name) {
    out.write_string(name)
  } else {
    out.write_char('"')
    write_escaped(out, name, 0, name.length(), false)
    out.write_char('"')
  }
}

///|
/// Whether a name reads back as itself without quotes: it is not empty, has
/// no whitespace and nothing that cannot be written directly, and does not
/// start like something else, a quoted name, a comment, `[`, or `{`.
fn is_plain_name(name : String) -> Bool {
  let n = name.length()
  if n == 0 {
    return false
  }
  let first = name.at(0)
  if first == '"' || first == '#' || first == '[' || first == '{' {
    return false
  }
  for i in 0..<n {
    if name.at(i) <= ' ' || name.at(i) == '\u{7F}' {
      return false
    }
  }
  true
}
