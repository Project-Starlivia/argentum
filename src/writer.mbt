// Writing follows the tree: what was read on a line is written on a line,
// and what was read below is written below.

///|
/// Writes a document as `.ag` text. Reading the text back gives the same
/// document.
///
/// Where the same thing can be written in more than one way, it is written
/// in one:
///
/// - a name with the value null and no children is `name!`, not `name: null`
/// - a string is written without quotes when it reads back as itself
/// - a number is written the way a `Double` is, so `1.0` is written `1`
/// - a blank line is put where list objects and objects meet at the
///   top level
///
/// What no text reads back as is an error:
///
/// - an empty `Nested`
/// - a name or a string with half of a surrogate pair
/// - lines, or values in brackets, more than 128 deep
///
/// # Example
/// ```mbt check
/// test {
///   let document : @argentum.Document = [
///     Object(Value(name="title", value=Raw(String("a b")), children=None)),
///     Object(Value(name="closed", value=Raw(Null), children=None)),
///   ]
///   inspect(@argentum.stringify(document), content="title: a b\nclosed!\n")
/// }
/// ```
pub fn stringify(document : Document) -> String raise WriteError {
  let out = StringBuilder()
  // Whether the line before was a list object. `None` before the first line.
  let mut after_item : Bool? = None
  for root in document {
    let is_item = root is ListObject(_)
    if after_item is Some(before) && before != is_item {
      out.write_char('\n')
    }
    after_item = Some(is_item)
    match root {
      Object(object) => write_object(out, object, 0)
      ListObject(list_object) => write_list_object(out, list_object, 0)
    }
  }
  out.to_string()
}

///|
/// Writes the lines below a line, `depth` tabs deep.
fn write_nested(
  out : StringBuilder,
  nested : Nested,
  depth : Int32,
) -> Unit raise WriteError {
  match nested {
    Objects([]) | List([]) =>
      raise WriteError("nothing below a line that has to have lines below it")
    Objects(objects) =>
      for object in objects {
        write_object(out, object, depth)
      }
    List(list_objects) =>
      for list_object in list_objects {
        write_list_object(out, list_object, depth)
      }
  }
}

///|
/// Writes the children of a line, if it has any.
fn write_children(
  out : StringBuilder,
  children : Nested?,
  depth : Int32,
) -> Unit raise WriteError {
  if children is Some(nested) {
    write_nested(out, nested, depth)
  }
}

///|
fn write_object(
  out : StringBuilder,
  object : Object,
  depth : Int32,
) -> Unit raise WriteError {
  indent(out, depth)
  write_object_line(out, object, depth)
}

///|
/// Writes an object and what is below it. The indent, and the `- `
/// of a list object, are already written.
fn write_object_line(
  out : StringBuilder,
  object : Object,
  depth : Int32,
) -> Unit raise WriteError {
  match object {
    Value(name~, value=Raw(Null), children=None) => {
      write_name(out, name, is_plain_name)
      out.write_string("!\n")
    }
    Value(name~, value~, children~) => {
      write_name(out, name, is_plain_name)
      out.write_string(": ")
      write_value(out, value, depth, false)
      out.write_char('\n')
      write_children(out, children, depth + 1)
    }
    Nested(name~, value~) => {
      write_name(out, name, is_plain_name)
      out.write_string(":\n")
      write_nested(out, value, depth + 1)
    }
  }
}

///|
fn write_list_object(
  out : StringBuilder,
  list_object : ListObject,
  depth : Int32,
) -> Unit raise WriteError {
  indent(out, depth)
  out.write_string("- ")
  match list_object {
    Object(object) => write_object_line(out, object, depth)
    ValueObject(value~, children~) => {
      write_value(out, value, depth, true)
      out.write_char('\n')
      write_children(out, children, depth + 1)
    }
  }
}

///|
/// Writes the tabs a line starts with. Fails past the depth a line can have.
fn indent(out : StringBuilder, depth : Int32) -> Unit raise WriteError {
  if depth > MAX_NESTING {
    raise WriteError("lines more than \{MAX_NESTING} tabs deep")
  }
  for _ in 0..<depth {
    out.write_char('\t')
  }
}

///|
/// Writes a name: as it is if it reads back as itself, and in quotes
/// otherwise. `is_plain` says which, for where the name is written.
fn write_name(
  out : StringBuilder,
  name : String,
  is_plain : (String) -> Bool,
) -> Unit raise WriteError {
  if has_half_pair(name) {
    raise WriteError("a name has half of a surrogate pair")
  }
  if is_plain(name) {
    out.write_string(name)
  } else {
    write_quoted(out, name)
  }
}
