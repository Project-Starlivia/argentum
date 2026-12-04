// The numbers of the nodes of a `FlatDocument`, for every target but
// JavaScript.

///|
type Nodes = FixedArray[Int32]

///|
/// Room for `n` numbers, all 0.
fn nodes_make(n : Int32) -> Nodes {
  FixedArray::make(n, 0)
}

///|
/// Room for `n` numbers, the first `used` of which are those of `nodes`.
fn nodes_grow(nodes : Nodes, n : Int32, used : Int32) -> Nodes {
  let larger = FixedArray::make(n, 0)
  FixedArray::unsafe_blit(larger, 0, nodes, 0, used)
  larger
}
