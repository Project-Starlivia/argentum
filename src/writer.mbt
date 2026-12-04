// Writing gives one text for one tree. How a value is written, in brackets
// or on nested lines, is decided here: the tree does not say.

///|
/// How long a line may be for its value to be written in brackets, counted
/// in UTF-16 code units, with a tab as one.
const MAX_WIDTH : Int32 = 80

///|
/// Writes a document as `.ag` text. Reading the text back gives the same
/// document.
///
/// Where the same thing can be written in more than one way, it is written
/// in one:
///
/// - an object without a name is written after `- `, and an object with a
///   name is written without it
/// - a name with the value null and no children is `name!`, not `name: null`
/// - a string is written without quotes when it reads back as itself
/// - a number is written the way a `Double` is, so `1.0` is written `1`
/// - a value that is objects is written in brackets when the line is at
///   most 80 long, and on nested lines otherwise: in `[…]` when one of them
///   has no name, and in `{…}` when all have one
///
/// Some values can only be written in brackets, whatever the length: the
/// value of an object without a name, and the value of an object that has
/// children.
///
/// What no text reads back as is an error:
///
/// - children that are empty
/// - a name or a string with half of a surrogate pair
/// - objects more than 128 deep
/// - a value that has to be written in brackets and cannot be: one of its
///   objects has children
///
/// # Example
/// ```mbt check
/// test {
///   let document : @argentum.Document = [
///     { name: Some("title"), value: Raw(String("a b")), children: None, },
///     { name: Some("closed"), value: Raw(Null), children: None, },
///     { name: None, value: Raw(Boolean(true)), children: None, },
///   ]
///   inspect(
///     @argentum.stringify(document),
///     content="title: a b\nclosed!\n- true\n",
///   )
/// }
/// ```
pub fn stringify(document : Document) -> String raise WriteError {
  let out = StringBuilder()
  write_objects(out, document, 0)
  out.to_string()
}

///|
/// Writes objects, each on its line, `depth` tabs deep.
fn write_objects(
  out : StringBuilder,
  objects : Array[Object],
  depth : Int32,
) -> Unit raise WriteError {
  for object in objects {
    write_object(out, object, depth)
  }
}

///|
/// Writes an object and what is nested in it.
fn write_object(
  out : StringBuilder,
  object : Object,
  depth : Int32,
) -> Unit raise WriteError {
  let { name, value, children, } = object
  if children is Some([]) {
    raise WriteError("children with nothing in them")
  }
  indent(out, depth)
  match (name, value, children) {
    (None, _, _) => {
      out.write_string("- ")
      write_value(out, value, depth, true)
      out.write_char('\n')
    }
    (Some(name), Raw(Null), None) => {
      write_name(out, name, is_plain_name)
      out.write_string("!\n")
    }
    (Some(name), Objects(objects), None) => {
      let head = StringBuilder()
      write_name(head, name, is_plain_name)
      let head = head.to_string()
      out.write_string(head)
      // In brackets when the line is short enough, and when there is nothing
      // to nest.
      match inline_text(objects) {
        Some(text) if objects.is_empty() ||
          depth + head.length() + 2 + text.length() <= MAX_WIDTH => {
          out.write_string(": ")
          out.write_string(text)
          out.write_char('\n')
        }
        _ => {
          if objects.is_empty() {
            raise WriteError(
              "a value in brackets more than \{MAX_NESTING} deep",
            )
          }
          out.write_string(":\n")
          write_objects(out, objects, depth + 1)
        }
      }
    }
    (Some(name), _, _) => {
      write_name(out, name, is_plain_name)
      out.write_string(": ")
      write_value(out, value, depth, false)
      out.write_char('\n')
    }
  }
  if children is Some(children) {
    write_objects(out, children, depth + 1)
  }
}

///|
/// The objects in brackets, or `None` if they cannot be written so.
fn inline_text(objects : Array[Object]) -> String? {
  let text = StringBuilder()
  try write_inline(text, objects, 1) catch {
    _ => None
  } noraise {
    _ => Some(text.to_string())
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
