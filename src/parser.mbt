// Reading follows the shape of the tree: the lines below a line are read
// with it. Nothing is kept half-built; each function returns what it has
// read.

///|
/// How deep the lines, and the values inside brackets, can be nested.
/// SPEC.md sets it, so that every parser gives the same answer.
const MAX_NESTING : Int32 = 128

///|
/// The lines of a text, and how far they have been read.
priv struct Lines {
  all : Array[StringView]
  /// The index of the next line to read.
  mut at : Int32
  /// How many tabs the last line with a name or list item had: a line can be
  /// at most one deeper. -1 before the first line.
  mut last_depth : Int32
}

///|
/// One line, measured.
priv struct Line {
  text : StringView
  /// Counted from 1.
  number : Int32
  /// Where its content ends: trailing whitespace is ignored.
  end : Int32
  /// How many tabs it starts with.
  depth : Int32
}

///|
/// What can be below a line.
priv enum Below {
  Anything
  /// Below `name!`.
  NothingAfterBang
}

///|
/// Reads the text of a file: its lines without a tab, in order, each with
/// what is below it.
///
/// At the top level, lines with a name and list items can follow each other.
/// A file without lines is an empty document.
///
/// Turning the bytes of a file into text is left to the caller: decode them as
/// UTF-8, and reject bytes that are not UTF-8 instead of replacing them.
/// A U+FEFF at the very start, the BOM, is ignored.
pub fn parse(input : String) -> Document raise ParseError {
  let lines : Lines = { all: split_lines(input), at: 0, last_depth: -1, }
  let document : Array[RootObject] = []
  while true {
    guard next_in_block(lines, 0, Anything) is Some((l, kind)) else { break }
    lines.take(0)
    document.push(
      match kind {
        Named(name) => RootObject::Object(read_object(lines, l, name))
        NamedListItem(name) =>
          ListObject(ListObject::Object(read_object(lines, l, name)))
        UnnamedListItem(start) => ListObject(read_value_object(lines, l, start))
      },
    )
  }
  document
}

///|
/// Reads what is below a line: the lines that are `depth` tabs deep.
/// `None` if no line is that deep. The lines are all of one kind.
fn read_below(
  lines : Lines,
  depth : Int32,
  below : Below,
) -> Nested? raise ParseError {
  // The first line says which kind they are.
  guard next_in_block(lines, depth, below) is Some((_, first)) else {
    return None
  }
  let nested = match first {
    Named(_) => Nested::Objects(read_objects(lines, depth))
    NamedListItem(_) | UnnamedListItem(_) =>
      Nested::List(read_list_objects(lines, depth))
  }
  // A line that is still this deep is of the other kind.
  if next_in_block(lines, depth, Anything) is Some((l, kind)) {
    raise fail(
      Mixed,
      l.number,
      depth,
      l.end,
      if kind is Named(_) {
        "a line without `- ` among list items"
      } else {
        "a list item among lines without `- `"
      },
      help="below a line, the lines all start with `- `, or none does",
    )
  }
  Some(nested)
}

///|
/// Reads lines with a name, for as long as the next line that deep is one.
fn read_objects(lines : Lines, depth : Int32) -> Array[Object] raise ParseError {
  let all : Array[Object] = []
  while true {
    guard next_in_block(lines, depth, Anything) is Some((l, Named(name))) else {
      break
    }
    lines.take(depth)
    all.push(read_object(lines, l, name))
  }
  all
}

///|
/// Reads list items, for as long as the next line that deep is one.
fn read_list_objects(
  lines : Lines,
  depth : Int32,
) -> Array[ListObject] raise ParseError {
  let all : Array[ListObject] = []
  while true {
    guard next_in_block(lines, depth, Anything) is Some((l, kind)) else {
      break
    }
    match kind {
      Named(_) => break
      NamedListItem(name) => {
        lines.take(depth)
        all.push(ListObject::Object(read_object(lines, l, name)))
      }
      UnnamedListItem(start) => {
        lines.take(depth)
        all.push(read_value_object(lines, l, start))
      }
    }
  }
  all
}

///|
/// Looks at the next line that is `depth` tabs deep, and says what kind of
/// line it is. The line is not taken. `None` when there is none: at a
/// shallower line, or at the end of the text.
///
/// Whatever is wrong with the line itself is an error here: its indentation,
/// its kind, and being below a line that nothing can be below.
fn next_in_block(
  lines : Lines,
  depth : Int32,
  below : Below,
) -> (Line, LineKind)? raise ParseError {
  guard lines.peek() is Some(l) else { return None }
  let s = l.text
  // The indentation comes first: without it, nothing says where the line
  // belongs.
  if s[l.depth] == ' ' {
    let mut after = l.depth
    while after < l.end && s[after] == ' ' {
      after += 1
    }
    raise fail(
      Space,
      l.number,
      l.depth,
      after,
      "a space in the indentation",
      help="indent with tabs",
    )
  }
  let allowed = lines.last_depth + 1
  if l.depth > allowed {
    raise fail(
      TooDeep,
      l.number,
      allowed,
      l.depth,
      "\{l.depth - allowed} tab(s) too deep",
      help="a line can be at most one tab deeper than the line before it",
    )
  }
  // A shallower line belongs further up.
  if l.depth < depth {
    return None
  }
  if depth > MAX_NESTING {
    raise fail(
      TooNested,
      l.number,
      0,
      depth,
      "more than \{MAX_NESTING} tabs deep",
      help="a line can have at most \{MAX_NESTING} tabs",
    )
  }
  let kind = read_kind(s, depth, l.end, l.number)
  if below is NothingAfterBang {
    raise fail(
      AfterBang,
      l.number,
      depth,
      l.end,
      "a line below `name!`",
      help="`name!` has nothing below it; write `name:` to put lines below",
    )
  }
  Some((l, kind))
}

///|
/// Reads a line with a name, already taken, and what is below it.
fn read_object(lines : Lines, l : Line, name : Name) -> Object raise ParseError {
  let { text: name, from, to, ending, } = name
  match ending {
    Bang => {
      read_below(lines, l.depth + 1, NothingAfterBang) |> ignore
      Value(name~, value=Raw(Null), children=None)
    }
    Colon => {
      guard read_below(lines, l.depth + 1, Anything) is Some(value) else {
        raise fail(
          NoChildren,
          l.number,
          from,
          to,
          "`\{name}:` has nothing below it",
          help="write `\{name}!` if there is nothing",
        )
      }
      Nested(name~, value~)
    }
    ColonValue(start) => {
      let value = read_value(lines, l, start)
      let children = read_below(lines, l.depth + 1, Anything)
      Value(name~, value~, children~)
    }
  }
}

///|
/// Reads a list item without a name, already taken, and what is below it.
/// Its value starts at `l.text[start]`.
fn read_value_object(
  lines : Lines,
  l : Line,
  start : Int32,
) -> ListObject raise ParseError {
  let value = read_value(lines, l, start)
  let children = read_below(lines, l.depth + 1, Anything)
  ValueObject(value~, children~)
}

///|
/// Reads the value that starts at `l.text[start]` and goes to the end of the
/// line. A multi-line value goes on over the next lines, which are taken.
fn read_value(lines : Lines, l : Line, start : Int32) -> Value raise ParseError {
  let s = l.text
  let first = s[start]
  let last = s[l.end - 1]
  if first == '"' && l.end - start == 1 {
    Raw(String(read_multiline(lines, l, start)))
  } else if first == '"' && last == '"' {
    Raw(String(unescape(s, start + 1, l.end - 1, l.number, true)))
  } else if (first == '[' && last == ']') || (first == '{' && last == '}') {
    let (inline, after) = read_inline(s, start, l.end, l.number, 1)
    if after != l.end {
      let rest = skip_whitespace(s, after, l.end)
      raise fail(
        ListBracket,
        l.number,
        rest,
        l.end,
        if first == '[' {
          "text after the value list"
        } else {
          "text after the inline nodes"
        },
        help=if first == '[' {
          "quote the value if it is not a list"
        } else {
          "quote the value if it is not inline nodes"
        },
      )
    }
    Inline(inline)
  } else {
    Raw(read_plain(substring(s, start, l.end)))
  }
}

///|
/// Reads the lines of a multi-line value, up to the line that closes it.
/// `opener` is the line with the opening `"`, which is at `at`.
///
/// Nothing in between is a blank line, a comment, or a line with a name:
/// every line is a line of the value.
fn read_multiline(
  lines : Lines,
  opener : Line,
  at : Int32,
) -> String raise ParseError {
  let value : Array[String] = []
  let start = opener.depth + 1
  while true {
    guard lines.next() is Some(l) else {
      raise fail(
        UnclosedQuote,
        opener.number,
        at,
        at + 1,
        "the multi-line value is not closed",
        help="close it with a line of only `\"`, one tab deeper than this line",
      )
    }
    if l.end == 0 {
      value.push("")
      continue
    }
    if l.depth < start {
      raise fail(
        UnclosedQuote,
        l.number,
        l.depth,
        l.end,
        "the multi-line value is not closed",
        help="its lines are at least \{start} tab(s) deep, and it ends with a line of only `\"`",
      )
    }
    if l.end == start + 1 && l.text[start] == '"' {
      break
    }
    value.push(unescape(l.text, start, l.end, l.number, false))
  }
  value.join("\n")
}

///|
/// Takes the next line, whatever it is. `None` at the end of the text.
fn Lines::next(self : Lines) -> Line? raise ParseError {
  guard self.at < self.all.length() else { return None }
  let text = self.all[self.at]
  let number = self.at + 1
  self.at += 1
  check_chars(text, number)
  let end = content_end(text)
  Some({ text, number, end, depth: leading_tabs(text, end), })
}

///|
/// Takes the line that `peek` showed: a line `depth` tabs deep.
fn Lines::take(self : Lines, depth : Int32) -> Unit {
  self.at += 1
  self.last_depth = depth
}

///|
/// Looks at the next line that is not blank and not a comment, without
/// taking it. The blank lines and comments before it are passed over.
fn Lines::peek(self : Lines) -> Line? raise ParseError {
  while true {
    let before = self.at
    guard self.next() is Some(line) else { return None }
    if line.end > 0 && line.text[line.depth] != '#' {
      self.at = before
      return Some(line)
    }
  }
  None
}
