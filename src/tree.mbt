///|
/// What is under a node, and the top level of a file.
#derive(Eq)
pub(all) enum Children {
  /// Named nodes. Empty only for the top level of a file without nodes.
  Named(Array[Node])
  /// A list. `name: []` gives an empty one.
  List(Array[Item])
}

///|
/// A node with a name. With a value it is `name: value`; without one it is
/// `name:` when it has children, and `name!` when it has none.
#derive(Eq)
pub(all) struct Node {
  name : String
  value : String?
  children : Children?
  /// The line the node starts on, counted from 1.
  line : Int32
}

///|
/// An item of a list: a node without a name.
#derive(Eq)
pub(all) enum Item {
  /// `- value`. It can have children, like `name: value`.
  Value(String, children~ : Children?, line~ : Int32)
  /// `- [a, b]`: an item that is itself a list, written as a value list.
  Nested(Array[Inline], line~ : Int32)
}

///|
/// What a value list holds below its first level: values, and such lists.
/// Everything in it is on the line of the item it belongs to.
#derive(Eq)
pub(all) enum Inline {
  Value(String)
  Nested(Array[Inline])
}
