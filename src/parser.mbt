// Reading follows the shape of the tree: the lines below a line are read
// with it. Nothing is kept half-built; each function returns what it has
// read.

///|
/// How deep the lines, and the values inside brackets, can be nested.
/// SPEC.md sets it, so that every parser gives the same answer.
const MAX_NESTING : Int32 = 128

///|
/// Reads the text of a file: its lines without a tab, in order, each with
/// what is below it.
///
/// At the top level, objects and list objects can follow each other.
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
///       Object(Value(name="name", value=Raw(String("Argentum")), children=None)),
///       Object(Value(name="tags", value=Inline(List([_, _])), children=None)),
///       ListObject(ValueObject(value=Raw(Number(_)), children=None)),
///     ],
///   )
/// }
/// ```
pub fn parse(input : String) -> Document raise ParseError {
  let lines = Lines(input)
  let document : Array[RootObject] = []
  while true {
    guard next_at(lines, 0) is Some(kind) else { break }
    document.push(
      match kind {
        Object => Object(read_object(lines))
        ListObject => ListObject(read_list_object(lines))
      },
    )
  }
  document
}

///|
/// Reads what is nested in a line: the lines that are `depth` tabs deep.
/// `None` if no line is that deep. The lines are all of one kind.
fn read_nested(lines : Lines, depth : Int32) -> Nested? raise ParseError {
  // The first line says which kind they are.
  guard next_at(lines, depth) is Some(first) else { return None }
  let nested : Nested = match first {
    Object => Objects(read_objects(lines, depth))
    ListObject => List(read_list_objects(lines, depth))
  }
  // A line that is still this deep is of the other kind.
  if next_at(lines, depth) is Some(kind) {
    let l = lines.line
    check_line(l, kind)
    raise fail(
      if kind is Object {
        ObjectAmongListObjects
      } else {
        ListObjectAmongObjects
      },
      l.number,
      depth,
      l.end,
    )
  }
  Some(nested)
}

///|
/// Reads objects, for as long as the next line that deep is one.
fn read_objects(lines : Lines, depth : Int32) -> Array[Object] raise ParseError {
  let all : Array[Object] = []
  while next_at(lines, depth) is Some(Object) {
    all.push(read_object(lines))
  }
  all
}

///|
/// Reads list objects, for as long as the next line that deep is one.
fn read_list_objects(
  lines : Lines,
  depth : Int32,
) -> Array[ListObject] raise ParseError {
  let all : Array[ListObject] = []
  while next_at(lines, depth) is Some(ListObject) {
    all.push(read_list_object(lines))
  }
  all
}

///|
/// Looks at the next line that is `depth` tabs deep, and says what kind of
/// line it is. The line is not taken: it is `lines.line`. `None` when there
/// is none: at a shallower line, or at the end of the text.
///
/// The indentation of the line is checked here, and that a `-` is not alone.
fn next_at(lines : Lines, depth : Int32) -> LineKind? raise ParseError {
  guard lines.peek() else { return None }
  let l = lines.line
  // The indentation comes first: without it, nothing says where the line
  // belongs. A line can be at most one tab deeper than the line before it.
  l.check_indent(lines.last_depth + 1)
  // A shallower line belongs further up.
  if l.depth < depth {
    return None
  }
  Some(read_kind(l.text, l.depth, l.end, l.number))
}

///|
/// Fails if the line `l`, which is of kind `kind`, is not well formed up to
/// its value. A line that is in the wrong place is checked first, so that
/// what is wrong with the line itself is what is reported.
fn check_line(l : Line, kind : LineKind) -> Unit raise ParseError {
  // After `- `, anything is a value.
  if kind is Object {
    ignore(read_name(l.text, l.depth, l.end, l.number))
  }
}

///|
/// Takes the line that `next_at` showed, which is an object, and reads it,
/// with what is nested in it.
fn read_object(lines : Lines) -> Object raise ParseError {
  let l = lines.line
  read_named(lines, l, read_name(l.text, l.depth, l.end, l.number))
}

///|
/// Takes the line that `next_at` showed, which is a list object, and reads
/// it, with what is nested in it.
fn read_list_object(lines : Lines) -> ListObject raise ParseError {
  let l = lines.line
  let at = after_dash(l.text, l.depth, l.end)
  // What follows `- ` is an object only if all of it reads as one.
  if may_be_object(l.text, at, l.end) {
    // The line number is only for the error, which is dropped.
    try read_name(l.text, at, l.end, 0) catch {
      _ => ()
    } noraise {
      name => return Object(read_named(lines, l, name))
    }
  }
  lines.take(l.depth)
  let value = read_value(lines, l, at)
  let children = read_nested(lines, l.depth + 1)
  ValueObject(value~, children~)
}

///|
/// Takes the line `l`, which `next_at` showed, and reads it as the object
/// with the name `name`, with what is nested in it.
fn read_named(lines : Lines, l : Line, name : Name) -> Object raise ParseError {
  lines.take(l.depth)
  let { text: name, from, to, ending, value: start, } = name
  match ending {
    Bang => {
      if next_at(lines, l.depth + 1) is Some(kind) {
        let nested = lines.line
        check_line(nested, kind)
        raise fail(LineBelowBang, nested.number, l.depth + 1, nested.end)
      }
      Value(name~, value=null_value, children=None)
    }
    Nested => {
      guard read_nested(lines, l.depth + 1) is Some(value) else {
        raise fail(NothingNested(name), l.number, from, to)
      }
      Nested(name~, value~)
    }
    Value => {
      let value = read_value(lines, l, start)
      let children = read_nested(lines, l.depth + 1)
      Value(name~, value~, children~)
    }
  }
}
