// Where a string that is not written as it reads is put together: one with
// an escape, or one over lines.
//
// On JavaScript a builder is a string that grows, and a new one costs
// nothing: using one again was measured to be slower there.

///|
/// The builder to put a string together in, empty.
fn scratch() -> StringBuilder {
  StringBuilder()
}

///|
/// The string that was put together in `out`, which `scratch` gave.
fn scratch_string(out : StringBuilder) -> String {
  out.to_string()
}
