///|
/// What is below a line, and what a file holds at its top level:
/// lines with a name, or a list.
#derive(Eq)
pub(all) enum Block {
  /// Lines with a name, written without `- `. Empty only for the top level of
  /// a file without lines.
  Named(Array[Named])
  /// A list: lines written with `- `. `name: []` gives an empty one.
  List(Array[ListItem])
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
/// What a list holds: one line that starts with `- `.
#derive(Eq)
pub(all) enum ListItem {
  /// `- value`: a value without a name. It can have a block, like a pair.
  Unnamed(String, block~ : Block?, line~ : Int32)
  /// `- name: value`, `- name:`, `- name!`: a line with a name.
  Named(Named)
  /// `- [a, b]`: a list in a list, written as an inline list.
  Nested(Array[NestedItem], line~ : Int32)
}

///|
/// What a list in a list holds: values, and lists. It is written inside an
/// inline list `[[a, b], c]`, so it has no name and no block, and all of it
/// is on the line of the list item it belongs to.
#derive(Eq)
pub(all) enum NestedItem {
  Value(String)
  Nested(Array[NestedItem])
}
