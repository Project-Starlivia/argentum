///|
/// What is under a node, or at the top level of a file.
#derive(Eq)
pub(all) enum Children {
  /// Nothing.
  Absent
  /// Named nodes. Empty only for the top level of a file without nodes.
  Named(Array[Node])
  /// List items: nodes without a name. `[]` gives an empty list.
  List(Array[Node])
}

///|
/// A node of the tree. A list item is a node without a name.
#derive(Eq)
pub(all) struct Node {
  name : String?
  mut value : String?
  mut children : Children
  /// The line the node starts on, counted from 1.
  line : Int32
}
