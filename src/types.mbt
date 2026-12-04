// The tree a file is read as. It keeps where a thing was written: on the
// line, or on the lines below. A tree that `parse` returns is written back
// by `stringify` the same way.
//
// The types allow only what can be written, with these exceptions, which
// `stringify` reports as an error:
//
// - an empty `Nested`
// - a string with half of a surrogate pair
// - lines, or inline values, more than 128 deep

///|
/// What a document holds: its lines without a tab, in order. Objects
/// and list objects can follow each other here, and only here.
pub type Document = Array[RootObject]

///|
/// A line without a tab: an object, or a list object.
#derive(Eq, Debug)
pub(all) enum RootObject {
  /// `name: value`, `name:`, `name!`
  Object(Object)
  /// `- value`, `- name: value`
  ListObject(ListObject)
}

///|
/// An object: a line with a name.
#derive(Eq, Debug)
pub(all) enum Object {
  /// `name: value`: the value is on the line. The lines nested in it, if
  /// there are any, are its children. `name!` is this with the value null and no
  /// children.
  Value(name~ : String, value~ : Value, children~ : Nested?)
  /// `name:`: the value is the lines nested in it. It has no children.
  Nested(name~ : String, value~ : Nested)
}

///|
pub fn Object::name(self : Object) -> String {
  match self {
    Value(name~, ..) | Nested(name~, ..) => name
  }
}

///|
/// A list object: a line that starts with `- `.
#derive(Eq, Debug)
pub(all) enum ListObject {
  /// `- name: value`, `- name:`, `- name!`: an object.
  Object(Object)
  /// `- value`: a value object, a value without a name. The lines nested
  /// in it, if there are any, are its children.
  ValueObject(value~ : Value, children~ : Nested?)
}

///|
/// The lines nested in a line, one tab deeper. They are all of one kind, and there is at least
/// one: `stringify` fails on an empty one.
#derive(Eq, Debug)
pub(all) enum Nested {
  /// A nested list: list objects.
  List(Array[ListObject])
  /// Nested objects.
  Objects(Array[Object])
}

///|
/// What is written on a line, after `name: ` or `- `.
#derive(Eq, Debug)
pub(all) enum Value {
  /// `a`, `1`, `true`, `null`, `"a b"`
  Raw(RawValue)
  /// `[a, b]`, `{x: 1}`
  Inline(Inline)
}

///|
/// A value written with brackets, all on one line.
#derive(Eq, Debug)
pub(all) enum Inline {
  /// `[a, b]`. `[]` has no values.
  List(Array[Value])
  /// `{x: 1, y: 2}`. `{}` has no pairs.
  Objects(Array[InlinePair])
}

///|
/// `x: 1` inside `{…}`. `x!` is the pair with the value null.
#derive(Eq, Debug)
pub(all) struct InlinePair {
  name : String
  value : Value
}

///|
/// A value that is not made of other values.
#derive(Eq, Debug)
pub(all) enum RawValue {
  String(String)
  Boolean(Bool)
  Number(Number)
  Null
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
