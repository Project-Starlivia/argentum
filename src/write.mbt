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
