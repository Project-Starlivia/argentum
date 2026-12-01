///|
/// What a file holds at its top level, and what a pair, a group, or an item
/// holds below it: entries, or a list.
#derive(Eq)
pub(all) enum Structure {
  /// Lines with a name. Empty only for the top level of a file without lines.
  Entries(Array[Entry])
  /// The items of a list. `name: []` gives an empty one.
  List(Array[Item])
}

///|
/// A line with a name. `line` is the line it is on, counted from 1.
#derive(Eq)
pub(all) enum Entry {
  /// `name: value`: a name and a value. It can have a structure below it.
  Pair(name~ : String, value~ : String, structure~ : Structure?, line~ : Int32)
  /// `name!`: a name alone.
  Flag(name~ : String, line~ : Int32)
  /// `name:` with a structure below it, or `name: [a, b]`: a name without a value.
  Group(name~ : String, structure~ : Structure, line~ : Int32)
}

///|
pub fn Entry::name(self : Entry) -> String {
  match self {
    Pair(name~, ..) | Flag(name~, ..) | Group(name~, ..) => name
  }
}

///|
/// The line the entry is on, counted from 1.
pub fn Entry::line(self : Entry) -> Int32 {
  match self {
    Pair(line~, ..) | Flag(line~, ..) | Group(line~, ..) => line
  }
}

///|
/// An item of a list: a line without a name.
#derive(Eq)
pub(all) enum Item {
  /// `- value`. It can have a structure below it, like a pair.
  Value(String, structure~ : Structure?, line~ : Int32)
  /// `- [a, b]`: an item that is itself a list, written as an inline list.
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
