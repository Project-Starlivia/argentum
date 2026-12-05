// Reading a text as a `Double`, with JavaScript.
//
// The core library reads it with 64-bit integers, which JavaScript does not
// have: a number at the two ends of what a `Double` holds took 0.3 ms to
// read. `Number` gives the nearest `Double` for up to 20 digits, and no text
// with more than 17 comes here.

///|
extern "js" fn js_number(text : String) -> Double =
  #| (text) => Number(text)

///|
/// The `Double` nearest to a text that has the form of a number. An
/// infinity when the number is too large for a `Double`.
fn read_double(text : StringView) -> Double {
  js_number(text.to_owned())
}
