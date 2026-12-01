///|
/// What is below a line, and what a file holds at its top level:
/// lines with a name, or a list.
#derive(Eq)
pub(all) enum Block {
  /// Lines with a name. Empty only for the top level of a file without lines.
  Named(Array[Named])
  /// The items of a list. `name: []` gives an empty one.
  List(Array[Element])
}

///|
/// A line with a name. `line` is the line it is on, counted from 1.
#derive(Eq)
pub(all) enum Named {
  /// `name: value`: a name and a value. It can have a block.
  Pair(name~ : String, value~ : String, block~ : Block?, line~ : Int32)
  /// `name!`: a name alone.
  Flag(name~ : String, line~ : Int32)
  /// `name:` with a block, or `name: [a, b]`: a name without a value.
  Group(name~ : String, block~ : Block, line~ : Int32)
}

///|
pub fn Named::name(self : Named) -> String {
  match self {
    Pair(name~, ..) | Flag(name~, ..) | Group(name~, ..) => name
  }
}

///|
/// The line it is on, counted from 1.
pub fn Named::line(self : Named) -> Int32 {
  match self {
    Pair(line~, ..) | Flag(line~, ..) | Group(line~, ..) => line
  }
}

///|
/// `- value`: a line without a name. It is only found in a list.
/// It can have a block, like a pair.
#derive(Eq)
pub(all) struct Item {
  value : String
  block : Block?
  /// The line it is on, counted from 1.
  line : Int32
}

///|
/// What a list holds.
#derive(Eq)
pub(all) enum Element {
  /// `- value`
  Item(Item)
  /// `- [a, b]`: a list in a list, written as an inline list.
  Nested(Array[Inline], line~ : Int32)
}

///|
/// What an inline list `[a, b]` holds below its first level: values, and
/// inline lists. All of it is on the line of the item it belongs to.
#derive(Eq)
pub(all) enum Inline {
  Value(String)
  Nested(Array[Inline])
}
