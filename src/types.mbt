// The tree a file is read as. It holds what is written, not how: a value in
// brackets and the same value on nested lines are the same tree, and so are
// `- name: a` and `name: a`.
//
// The types allow only what can be written, with these exceptions, which
// `stringify` reports as an error:
//
// - children that are empty
// - a string with half of a surrogate pair
// - lines more than 128 tabs deep

///|
/// What a document holds: its objects, in order.
pub type Document = Array[Object]

///|
/// An object: `name: value`, `name:`, `name!`, or `- value`.
#derive(Eq, Debug)
pub(all) struct Object {
  /// `None` for `- value`. The `- ` before a name changes nothing:
  /// `- name: a` is the same object as `name: a`.
  name : String?
  /// What is written on the line. For `name:`, the lines nested in it.
  /// `name!` has the value null.
  value : Value
  /// The lines nested in a line that has its value on it. `None` when there
  /// are none, and for `name:`, where they are the value.
  children : Array[Object]?
}

///|
/// An object with a name: `name: value`, with `children` nested in it if
/// there are any.
pub fn Object::named(
  name : String,
  value : Value,
  children? : Array[Object],
) -> Object {
  { name: Some(name), value, children, }
}

///|
/// An object without a name: `- value`, with `children` nested in it if
/// there are any.
pub fn Object::unnamed(value : Value, children? : Array[Object]) -> Object {
  { name: None, value, children, }
}

///|
/// The value of an object.
#derive(Eq, Debug)
pub(all) enum Value {
  /// `a`, `"a b"`
  String(String)
  /// `true`, `false`
  Boolean(Bool)
  /// `1`, `-0.5`, `1e3`
  Number(Number)
  /// `null`, and the value of `name!`
  Null
  /// `[a, b]`, `{x: 1}`, or the lines nested in `name:`. `[]` and `{}` have
  /// no objects.
  Objects(Array[Object])
}

///|
/// A number. It is made with `Number::from_double` or `Number::parse`, which
/// keep these true:
///
/// - `Double` is finite
/// - `Text` is the text of a number, in the form SPEC.md gives, that a
///   `Double` cannot hold: written back from a `Double`, it would be another
///   number
///
/// How a number was written is not kept: `1`, `1.0` and `1e0` are the same
/// `Double(1)`.
#derive(Eq, Debug)
pub enum Number {
  Double(Double)
  Text(String)
}
