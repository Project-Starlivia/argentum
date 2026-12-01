///|
/// What is below a line, and what a file holds at its top level:
/// lines with a name, or a list.
#derive(Eq, Debug)
pub(all) enum Block {
  /// Lines with a name, written without `- `. Empty only for the top level of
  /// a file without lines.
  Named(Array[Named])
  /// A list: lines written with `- `. It is never empty; an empty list is the
  /// inline list `[]`.
  List(Array[ListItem])
}

///|
/// A line with a name, called by what it has besides the name.
/// `line` is the line it is on, counted from 1.
#derive(Eq, Debug)
pub(all) enum Named {
  /// `name: value`
  Value(name~ : String, value~ : String, line~ : Int32)
  /// `name: value`, and a block below it
  ValueBlock(name~ : String, value~ : String, block~ : Block, line~ : Int32)
  /// `name:`, and a block below it
  Block(name~ : String, block~ : Block, line~ : Int32)
  /// `name: [a, b]`. Nothing can be below it.
  InlineList(name~ : String, items~ : Array[Inline], line~ : Int32)
  /// `name!`: nothing but the name
  Flag(name~ : String, line~ : Int32)
}

///|
pub fn Named::name(self : Named) -> String {
  match self {
    Value(name~, ..)
    | ValueBlock(name~, ..)
    | Block(name~, ..)
    | InlineList(name~, ..)
    | Flag(name~, ..) => name
  }
}

///|
/// The line it is on, counted from 1.
pub fn Named::line(self : Named) -> Int32 {
  match self {
    Value(line~, ..)
    | ValueBlock(line~, ..)
    | Block(line~, ..)
    | InlineList(line~, ..)
    | Flag(line~, ..) => line
  }
}

///|
/// Its value, if it has one.
pub fn Named::value(self : Named) -> String? {
  match self {
    Value(value~, ..) | ValueBlock(value~, ..) => Some(value)
    Block(..) | InlineList(..) | Flag(..) => None
  }
}

///|
/// The block below it, if it has one.
pub fn Named::block(self : Named) -> Block? {
  match self {
    ValueBlock(block~, ..) | Block(block~, ..) => Some(block)
    Value(..) | InlineList(..) | Flag(..) => None
  }
}

///|
/// What a list holds: one line that starts with `- `.
#derive(Eq, Debug)
pub(all) enum ListItem {
  /// `- value`: a value without a name. It can have a block, like a pair.
  Unnamed(String, block~ : Block?, line~ : Int32)
  /// `- name: value`, `- name:`, `- name!`, `- name: [a, b]`: a line with a name.
  Named(Named)
  /// `- [a, b]`: an inline list. Nothing can be below it.
  InlineList(Array[Inline], line~ : Int32)
}

///|
/// What an inline list `[a, [b, c]]` holds: values, and inline lists.
/// It has no names and no blocks, and all of it is on one line.
#derive(Eq, Debug)
pub(all) enum Inline {
  Value(String)
  InlineList(Array[Inline])
}
