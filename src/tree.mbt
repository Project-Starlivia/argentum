///|
/// A sequence of nodes: the top level of a file, or the children of a node.
/// They are all named, or all items of a list.
#derive(Eq)
pub(all) enum Nodes {
  /// Named nodes. Empty only for the top level of a file without nodes.
  Named(Array[Node])
  /// The items of a list. `name: []` gives an empty one.
  Items(Array[Item])
}

///|
/// A node with a name. With a value it is `name: value`; without one it is
/// `name:` when it has children, and `name!` when it has none.
#derive(Eq)
pub(all) struct Node {
  name : String
  value : String?
  children : Nodes?
  /// The line the node starts on, counted from 1.
  line : Int32
}

///|
/// An item of a list: a node without a name.
#derive(Eq)
pub(all) enum Item {
  /// `- value`. It can have children, like `name: value`.
  Value(String, children~ : Nodes?, line~ : Int32)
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
