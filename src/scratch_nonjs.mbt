// Where a string that is not written as it reads is put together: one with
// an escape, or one over lines.

///|
/// One builder, used again and again, so that reading such a string takes
/// memory once, for the string, and not for a builder each time.
let scratch_builder : StringBuilder = StringBuilder(capacity=256)

///|
/// How long a string can be for `scratch_builder` to keep the room it took.
const SCRATCH_KEPT : Int32 = 4096

///|
/// The builder to put a string together in, empty. The string is taken out
/// with `scratch_string` before this is called again.
fn scratch() -> StringBuilder {
  scratch_builder.reset()
  scratch_builder
}

///|
/// The string that was put together in `out`, which `scratch` gave. The
/// room of a long string is given back.
fn scratch_string(out : StringBuilder) -> String {
  let string = out.to_string()
  if string.length() > SCRATCH_KEPT {
    out.reset(keep_capacity=false)
  }
  string
}
