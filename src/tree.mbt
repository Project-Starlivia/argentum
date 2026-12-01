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
/// A line with a name. `line` is the line it is on, counted from 1.
#derive(Eq, Debug)
pub(all) enum Named {
  /// `name: value`: a name and a value. It can have a block.
  Pair(name~ : String, value~ : String, block~ : Block?, line~ : Int32)
  /// `name!`: a name alone.
  Flag(name~ : String, line~ : Int32)
  /// `name:` with a block: a name without a value.
  Section(name~ : String, block~ : Block, line~ : Int32)
  /// `name: [a, b]`: a name and an inline list. Nothing can be below it.
  InlineList(name~ : String, items~ : Array[Inline], line~ : Int32)
}

///|
pub fn Named::name(self : Named) -> String {
  match self {
    Pair(name~, ..)
    | Flag(name~, ..)
    | Section(name~, ..)
    | InlineList(name~, ..) => name
  }
}

///|
/// The line it is on, counted from 1.
pub fn Named::line(self : Named) -> Int32 {
  match self {
    Pair(line~, ..)
    | Flag(line~, ..)
    | Section(line~, ..)
    | InlineList(line~, ..) => line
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
