// The numbers of the nodes of a `FlatDocument`, for JavaScript: an
// `Int32Array`. An array of JavaScript is slower to make and to write to.

///|
#external
priv type Nodes

///|
/// Room for `n` numbers, all 0.
extern "js" fn nodes_make(n : Int32) -> Nodes =
  #| (n) => new Int32Array(n)

///|
/// Room for `n` numbers, the first `used` of which are those of `nodes`.
extern "js" fn nodes_grow(nodes : Nodes, n : Int32, used : Int32) -> Nodes =
  #| (nodes, n, used) => {
  #|   const larger = new Int32Array(n);
  #|   larger.set(nodes.subarray(0, used));
  #|   return larger;
  #| }

///|
extern "js" fn Nodes::length(self : Nodes) -> Int32 =
  #| (nodes) => nodes.length

///|
#alias("_[_]")
extern "js" fn Nodes::at(self : Nodes, i : Int32) -> Int32 =
  #| (nodes, i) => nodes[i]

///|
#alias("_[_]=_")
extern "js" fn Nodes::put(self : Nodes, i : Int32, value : Int32) -> Unit =
  #| (nodes, i, value) => { nodes[i] = value }
