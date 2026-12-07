// Reading follows the shape of the tree: the lines nested in a line are read
// with it. Nothing is kept half-built; each function returns what it has
// read.
//
// A block is the objects that follow each other at one column. A line that
// is deeper than the place of the object before it is nested in that object,
// and opens a block at its own column.

///|
/// How deep blocks, and the values inside brackets, can be nested. SPEC.md
/// sets it, so that every parser gives the same answer.
const MAX_NESTING : Int32 = 128

///|
/// Reads the text of a file: its objects, in order, each with what is nested
/// in it.
///
/// A file without lines is an empty document.
///
/// Turning the bytes of a file into text is left to the caller: decode them as
/// UTF-8, and reject bytes that are not UTF-8 instead of replacing them.
/// A U+FEFF at the very start, the BOM, is ignored.
///
/// # Example
/// ```mbt check
/// test {
///   let document = @argentum.parse("name: Argentum\ntags: [a, b]\n- 1")
///   assert_true(
///     document
///     is [
///       { name: Some("name"), value: String("Argentum"), children: None, },
///       { name: Some("tags"), value: Objects([_, _]), children: None, },
///       { name: None, value: Number(_), children: None, },
///     ],
///   )
/// }
/// ```
pub fn parse(text : String) -> Document raise ParseError {
  let lines = Lines(text)
  guard lines.peek() else { return [] }
  // The first object sets the column of the text, whatever it is.
  let objects = read_objects(lines, lines.line.column, 0)
  // A line that is left is shallower than that.
  if lines.peek() {
    raise unmatched(lines.line)
  }
  objects
}

///|
/// Reads what is nested in an object at the column `place`: the block that
/// the next line opens, if it is deeper than `place`. `None` if it is not.
/// `depth` is how many blocks that block is nested in.
fn read_nested(
  lines : Lines,
  place : Int32,
  depth : Int32,
) -> Array[Object]? raise ParseError {
  guard next_deeper(lines, place) is Some(l) else { return None }
  if depth > MAX_NESTING {
    raise fail(NestedTooDeep, l.number, 0, l.indent)
  }
  Some(read_objects(lines, l.column, depth))
}

///|
/// Looks at the next line, if it is nested in an object at the column
/// `place`: deeper than it, and not the line that closes brackets. The line
/// is not taken.
fn next_deeper(lines : Lines, place : Int32) -> Line? raise ParseError {
  guard lines.peek() else { return None }
  let l = lines.line
  if l.column > place && !lines.is_closer(l) {
    Some(l)
  } else {
    None
  }
}

///|
/// Reads the objects of the block at `column`, which is nested in `depth`
/// blocks: for as long as the next line is at `column`. It ends at a
/// shallower line, at the line that closes brackets, and at the end of the
/// text.
fn read_objects(
  lines : Lines,
  column : Int32,
  depth : Int32,
) -> Array[Object] raise ParseError {
  let all : Array[Object] = []
  while lines.peek() {
    let l = lines.line
    if l.column < column || lines.is_closer(l) {
      break
    }
    // A deeper line is taken by the object before it. One that is left is
    // at the column of no open block.
    if l.column > column {
      raise unmatched(l)
    }
    all.push(read_item(lines, l, l.indent, l.column, depth))
  }
  all
}

///|
/// Takes the line `l`, which is the next one, and reads the object written
/// at `l.text[at]`, which is at the column `place`, with what is nested in
/// it: a list object when a `- ` is there, and an object with a name
/// otherwise. `depth` is how many blocks the object is nested in.
///
/// `- ` followed by an object, or by another `- `, opens a block at the
/// column where what follows is written. The list object has that block as
/// its value: what follows, and the lines at its column.
fn read_item(
  lines : Lines,
  l : Line,
  at : Int32,
  place : Int32,
  depth : Int32,
) -> Object raise ParseError {
  let s = l.text
  match read_dash(s, at, l.end) {
    NoDash =>
      read_named(lines, l, read_name(s, at, l.end, l.number), place, depth)
    Alone => raise fail(NothingAfterDash, l.number, at, l.end)
    ListObject => {
      let next = after_dash(s, at, l.end)
      let inner = column_after(s, at + 1, place + 1, next)
      if read_dash(s, next, l.end) is NoDash {
        // What follows `- ` is an object only if all of it reads as one.
        if may_be_object(s, next, l.end) {
          // The line number is only for the error, which is dropped.
          try read_name(s, next, l.end, 0) catch {
            _ => ()
          } noraise {
            name => {
              check_depth(l, at, depth + 1)
              let first = read_named(lines, l, name, inner, depth + 1)
              return list_object_of(lines, first, inner, depth + 1)
            }
          }
        }
        lines.take()
        let value = read_value(lines, l, next, depth)
        let children = read_nested(lines, place, depth + 1)
        { name: None, value, children, }
      } else {
        check_depth(l, at, depth + 1)
        let first = read_item(lines, l, next, inner, depth + 1)
        list_object_of(lines, first, inner, depth + 1)
      }
    }
  }
}

///|
/// The list object whose value is the block at `column`: `first`, which was
/// written after its `- `, and the objects on the lines at that column.
fn list_object_of(
  lines : Lines,
  first : Object,
  column : Int32,
  depth : Int32,
) -> Object raise ParseError {
  let block = [first]
  block.append(read_objects(lines, column, depth))
  { name: None, value: Objects(block), children: None, }
}

///|
/// Fails if a block that the `-` at `l.text[at]` opens would be nested
/// deeper than a block can be.
fn check_depth(l : Line, at : Int32, depth : Int32) -> Unit raise ParseError {
  if depth > MAX_NESTING {
    raise fail(NestedTooDeep, l.number, at, l.end)
  }
}

///|
/// Fails if the line `l` is not well formed up to its value. A line that is
/// in the wrong place is checked first, so that what is wrong with the line
/// itself is what is reported.
fn check_line(l : Line) -> Unit raise ParseError {
  // After `- `, anything is a value.
  if read_kind(l.text, l.indent, l.end, l.number) is Object {
    ignore(read_name(l.text, l.indent, l.end, l.number))
  }
}

///|
/// Takes the line `l`, which is the next one inside `[` over lines, and
/// reads it: an object if all of it reads as one, and a value otherwise.
/// A `- ` is text here. What is nested in the line is read with it.
fn read_list_line(
  lines : Lines,
  l : Line,
  depth : Int32,
) -> Object raise ParseError {
  let at = l.indent
  if may_be_object(l.text, at, l.end) {
    // The line number is only for the error, which is dropped.
    try read_name(l.text, at, l.end, 0) catch {
      _ => ()
    } noraise {
      name => return read_named(lines, l, name, l.column, depth)
    }
  }
  lines.take()
  let value = read_value(lines, l, at, depth)
  let children = read_nested(lines, l.column, depth + 1)
  { name: None, value, children, }
}

///|
/// Takes the line `l`, which is the next one, and reads it as the object
/// with the name `name`, with what is nested in it. `place` is the column
/// the object is written at.
fn read_named(
  lines : Lines,
  l : Line,
  name : Name,
  place : Int32,
  depth : Int32,
) -> Object raise ParseError {
  lines.take()
  let { text: name, from, to, ending, value: start, } = name
  match ending {
    Bang => {
      if next_deeper(lines, place) is Some(nested) {
        check_line(nested)
        raise fail(LineNestedInBang, nested.number, nested.indent, nested.end)
      }
      { name: Some(name), value: null_value, children: None, }
    }
    Nested => {
      guard read_nested(lines, place, depth + 1) is Some(nested) else {
        raise fail(NothingNested(name), l.number, from, to)
      }
      { name: Some(name), value: Objects(nested), children: None, }
    }
    Value => {
      let value = read_value(lines, l, start, depth)
      let children = read_nested(lines, place, depth + 1)
      { name: Some(name), value, children, }
    }
  }
}

///|
/// Reads the lines in the brackets that the line `opener` opens at `at`,
/// with `[` or `{`, up to the line that closes them: a line with only the
/// closing bracket, at any column. `opener` is taken, and is nested in
/// `depth` blocks.
///
/// The lines are a block at the column of the first of them, whatever it is.
/// The blocks that are open outside the brackets are not looked at.
///
/// Inside `{`, a line is an object. Inside `[`, a line is read as what
/// follows `- `.
fn read_brackets(
  lines : Lines,
  opener : Line,
  at : Int32,
  depth : Int32,
) -> Array[Object] raise ParseError {
  let list = opener.text.unsafe_get(at) == '['
  let outer = lines.closer
  lines.closer = if list { ']' } else { '}' }
  let all : Array[Object] = []
  let mut column = -1
  while true {
    guard lines.peek() else {
      raise fail(BracketsNotClosed(list), opener.number, at, at + 1)
    }
    let l = lines.line
    if lines.is_closer(l) {
      lines.take()
      break
    }
    if column < 0 {
      if depth + 1 > MAX_NESTING {
        raise fail(NestedTooDeep, l.number, 0, l.indent)
      }
      column = l.column
    } else if l.column != column {
      raise unmatched(l)
    }
    all.push(
      if list {
        read_list_line(lines, l, depth + 1)
      } else {
        match read_kind(l.text, l.indent, l.end, l.number) {
          Object =>
            read_named(
              lines,
              l,
              read_name(l.text, l.indent, l.end, l.number),
              l.column,
              depth + 1,
            )
          ListObject =>
            raise fail(ListObjectInBraces, l.number, l.indent, l.end)
        }
      },
    )
  }
  lines.closer = outer
  all
}
