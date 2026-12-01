// Reading follows the shape of the tree: a block is read line by line, and a
// line is read with the block below it. Nothing is kept half-built; each
// function returns what it has read.

///|
/// How deep the lines, and the lists inside a value list, can be nested.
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
  /// Below a line written with a value list.
  NothingAfterList
}

///|
/// What is written after a name, or after `- `: a value, or a value list.
priv enum Value {
  Text(String)
  List(Array[Inline])
}

///|
/// Reads the text of a file: its blocks, in order.
///
/// At the top level, lines with a name and list items can follow each other.
/// Each run of one kind is a block, so two blocks next to each other are
/// never of the same kind. A file without lines has no blocks.
///
/// Turning the bytes of a file into text is left to the caller: decode them as
/// UTF-8, and reject bytes that are not UTF-8 instead of replacing them.
/// A U+FEFF at the very start, the BOM, is ignored.
pub fn parse(input : String) -> Array[Block] raise ParseError {
  let lines : Lines = { all: split_lines(input), at: 0, last_depth: -1, }
  let blocks : Array[Block] = []
  while true {
    guard read_block(lines, 0, Anything) is Some(block) else { break }
    blocks.push(block)
  }
  blocks
}

///|
/// Reads what is below a line: the one block that is `depth` tabs deep.
/// `None` if no line is that deep. Its lines are all of one kind.
fn read_below(
  lines : Lines,
  depth : Int32,
  below : Below,
) -> Block? raise ParseError {
  guard read_block(lines, depth, below) is Some(block) else { return None }
  // The block has ended. A line that is still this deep is of the other kind.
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
  Some(block)
}

///|
/// Reads one block: the lines of one kind that are `depth` tabs deep, lines
/// with a name or list items. It stops where the kind changes. `None` if no
/// line is that deep.
fn read_block(
  lines : Lines,
  depth : Int32,
  below : Below,
) -> Block? raise ParseError {
  // The first line says which kind of block this is.
  guard next_in_block(lines, depth, below) is Some((_, first)) else {
    return None
  }
  Some(
    match first {
      Named(_) => Named(read_named_lines(lines, depth))
      NamedListItem(_) | UnnamedListItem(_) =>
        List(read_list_items(lines, depth))
    },
  )
}

///|
/// Reads lines with a name, for as long as the next line of the block is one.
fn read_named_lines(
  lines : Lines,
  depth : Int32,
) -> Array[Named] raise ParseError {
  let all : Array[Named] = []
  while true {
    guard next_in_block(lines, depth, Anything) is Some((l, Named(name))) else {
      break
    }
    lines.take(depth)
    all.push(read_named(lines, l, name))
  }
  all
}

///|
/// Reads list items, for as long as the next line of the block is one.
fn read_list_items(
  lines : Lines,
  depth : Int32,
) -> Array[ListItem] raise ParseError {
  let all : Array[ListItem] = []
  while true {
    guard next_in_block(lines, depth, Anything) is Some((l, kind)) else {
      break
    }
    match kind {
      Named(_) => break
      NamedListItem(name) => {
        lines.take(depth)
        all.push(ListItem::Named(read_named(lines, l, name)))
      }
      UnnamedListItem(start) => {
        lines.take(depth)
        all.push(read_unnamed(lines, l, start))
      }
    }
  }
  all
}

///|
/// Looks at the next line of the block that is `depth` tabs deep, and says
/// what kind of line it is. The line is not taken. `None` when the block has
/// ended: at a shallower line, or at the end of the text.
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
  // A shallower line belongs to a block further up, which goes on with it.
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
  match below {
    Anything => ()
    NothingAfterBang =>
      raise fail(
        AfterBang,
        l.number,
        depth,
        l.end,
        "a line below `name!`",
        help="`name!` has nothing below it; write `name:` to put lines below",
      )
    NothingAfterList =>
      raise fail(
        ChildOfList,
        l.number,
        depth,
        l.end,
        "a line below a value list",
        help="a line written with a value list has nothing below it",
      )
  }
  Some((l, kind))
}

///|
/// Reads a line with a name, already taken, and the block below it.
fn read_named(lines : Lines, l : Line, name : Name) -> Named raise ParseError {
  let { text: name, from, to, ending, } = name
  let line = l.number
  match ending {
    Bang => {
      read_below(lines, l.depth + 1, NothingAfterBang) |> ignore
      Flag(name~, line~)
    }
    Colon => {
      guard read_below(lines, l.depth + 1, Anything) is Some(block) else {
        raise fail(
          NoChildren,
          line,
          from,
          to,
          "`\{name}:` has nothing below it",
          help="write `\{name}!` if there is nothing",
        )
      }
      Block(name~, block~, line~)
    }
    ColonValue(start) =>
      match read_value(lines, l, start) {
        Text(value) =>
          match read_below(lines, l.depth + 1, Anything) {
            Some(block) => ValueBlock(name~, value~, block~, line~)
            None => Value(name~, value~, line~)
          }
        List(items) => {
          read_below(lines, l.depth + 1, NothingAfterList) |> ignore
          InlineList(name~, items~, line~)
        }
      }
  }
}

///|
/// Reads a list item without a name, already taken, and the block below it.
/// Its value starts at `l.text[start]`.
fn read_unnamed(
  lines : Lines,
  l : Line,
  start : Int32,
) -> ListItem raise ParseError {
  let line = l.number
  match read_value(lines, l, start) {
    Text(value) => {
      let block = read_below(lines, l.depth + 1, Anything)
      ListItem::Unnamed(value, block~, line~)
    }
    List(items) => {
      read_below(lines, l.depth + 1, NothingAfterList) |> ignore
      ListItem::InlineList(items, line~)
    }
  }
}

///|
/// Reads what starts at `l.text[start]`: a value, or a value list. A
/// multi-line value goes on over the next lines, which are taken.
fn read_value(lines : Lines, l : Line, start : Int32) -> Value raise ParseError {
  let s = l.text
  let first = s[start]
  let last = s[l.end - 1]
  if first == '"' && l.end - start == 1 {
    Text(read_multiline(lines, l, start))
  } else if first == '"' && last == '"' {
    Text(unescape(s, start + 1, l.end - 1, l.number, true))
  } else if first == '[' && last == ']' {
    let (after, list) = read_list(s, start, l.end, l.number, 1)
    if after != l.end {
      let rest = skip_whitespace(s, after, l.end)
      raise fail(
        ListBracket,
        l.number,
        rest,
        l.end,
        "text after the value list",
        help="quote the value if it is not a list",
      )
    }
    List(list)
  } else {
    Text(substring(s, start, l.end))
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
/// Takes the line that `peek` showed: a line of the block `depth` tabs deep.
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
