// The same tree as `Document`, kept in one array of numbers instead of one
// piece of memory for every object. It is made to be read, not changed.
//
// Every object is a node of `NODE` numbers. What is in an object follows it:
// first the objects of its value, then the lines nested in it. A node says
// where each of the two ends, so that what is in it can be passed over in one
// step.
//
// A name or a string is two places in the text, which is kept. It is copied
// only where it is not written as it reads: with an escape, or over lines.

///|
/// How many numbers a node is.
const NODE : Int32 = 6

// What the numbers of a node are, counted from where it starts.

///|
/// What the value is, and the marks below.
const TAG : Int32 = 0

///|
/// Where the name starts in the text, or which of `strings` it is.
const NAME_FROM : Int32 = 1

///|
/// Where the name ends in the text.
const NAME_TO : Int32 = 2

///|
/// Where a string or a number starts in the text, or which of `strings` it
/// is. For objects, where they end: the lines nested in the node start there.
const VALUE_FROM : Int32 = 3

///|
/// Where a string or a number ends in the text.
const VALUE_TO : Int32 = 4

///|
/// Where the node ends, with everything in it: the next node starts there.
const END : Int32 = 5

// What a value is: the low bits of `TAG`.

///|
const KIND_STRING : Int32 = 0

///|
const KIND_TRUE : Int32 = 1

///|
const KIND_FALSE : Int32 = 2

///|
const KIND_NULL : Int32 = 3

///|
const KIND_NUMBER : Int32 = 4

///|
const KIND_OBJECTS : Int32 = 5

///|
const KIND_MASK : Int32 = 7

// The marks of `TAG`.

///|
/// The object has a name.
const HAS_NAME : Int32 = 8

///|
/// The name is one of `strings`.
const NAME_COPIED : Int32 = 16

///|
/// The value is a string that is one of `strings`.
const VALUE_COPIED : Int32 = 32

///|
/// A document that has been read, kept flat. It is read with `objects`, and
/// cannot be changed.
pub struct FlatDocument {
  /// The text that was read. Names and strings are places in it.
  priv text : String
  /// The nodes, one after the other.
  priv mut nodes : FixedArray[Int32]
  /// How many numbers of `nodes` are used.
  priv mut used : Int32
  /// How far the text had been read when the last line was taken: it says
  /// how much room the rest of the text will need.
  priv mut read_to : Int32
  /// The names and strings that are not written as they read.
  priv strings : Array[String]
}

///|
/// Objects that follow each other: those of a document, of a value, or the
/// lines nested in a line. They are gone over with `for object in objects`,
/// or, without taking memory for each step, with `is_empty`, `head` and
/// `rest`.
#valtype
pub struct FlatObjects {
  priv document : FlatDocument
  priv from : Int32
  priv to : Int32
}

///|
/// One object of a `FlatDocument`.
#valtype
pub struct FlatObject {
  priv document : FlatDocument
  priv at : Int32
}

///|
/// What the value of a `FlatObject` is.
#derive(Eq, Debug)
pub(all) enum FlatKind {
  String
  Boolean
  Number
  Null
  Objects
}

///|
/// The objects of the document without a tab, in order.
pub fn FlatDocument::objects(self : FlatDocument) -> FlatObjects {
  { document: self, from: 0, to: self.used, }
}

///|
/// Whether there are no objects.
pub fn FlatObjects::is_empty(self : FlatObjects) -> Bool {
  self.from == self.to
}

///|
/// The first of the objects. There has to be one: ask `is_empty` first.
pub fn FlatObjects::head(self : FlatObjects) -> FlatObject {
  guard! self.from < self.to
  { document: self.document, at: self.from, }
}

///|
/// The objects after the first. Empty when there are none.
pub fn FlatObjects::rest(self : FlatObjects) -> FlatObjects {
  if self.from == self.to {
    return self
  }
  {
    document: self.document,
    from: self.document.nodes[self.from + END],
    to: self.to,
  }
}

///|
/// The objects, in order.
pub fn FlatObjects::iter(self : FlatObjects) -> Iter[FlatObject] {
  let mut rest = self
  Iter::Iter(() => {
    if rest.is_empty() {
      None
    } else {
      let object = rest.head()
      rest = rest.rest()
      Some(object)
    }
  })
}

///|
/// Whether the object has a name. `- value` has none.
pub fn FlatObject::has_name(self : FlatObject) -> Bool {
  (self.document.nodes[self.at + TAG] & HAS_NAME) != 0
}

///|
/// The name of the object. Empty for an object without a name; a name can
/// be empty too, so `has_name` tells the two apart.
pub fn FlatObject::name(self : FlatObject) -> StringView {
  let { nodes, text, strings, .. } = self.document
  let at = self.at
  let tag = nodes[at + TAG]
  if (tag & NAME_COPIED) != 0 {
    strings[nodes[at + NAME_FROM]]
  } else {
    // Without a name, the two places are the same.
    text.unsafe_view(start=nodes[at + NAME_FROM], end=nodes[at + NAME_TO])
  }
}

///|
/// What the value of the object is. `name!` has the value null, and the
/// value of `name:` is the lines nested in it.
pub fn FlatObject::kind(self : FlatObject) -> FlatKind {
  match self.document.nodes[self.at + TAG] & KIND_MASK {
    KIND_STRING => String
    KIND_TRUE | KIND_FALSE => Boolean
    KIND_NULL => Null
    KIND_NUMBER => Number
    _ => Objects
  }
}

///|
/// The value, when it is a string. For a number, its text as it is written.
/// Empty for any other value.
pub fn FlatObject::string(self : FlatObject) -> StringView {
  let { nodes, text, strings, .. } = self.document
  let at = self.at
  let tag = nodes[at + TAG]
  if (tag & VALUE_COPIED) != 0 {
    strings[nodes[at + VALUE_FROM]]
  } else if (tag & KIND_MASK) is (KIND_STRING | KIND_NUMBER) {
    text.unsafe_view(start=nodes[at + VALUE_FROM], end=nodes[at + VALUE_TO])
  } else {
    ""
  }
}

///|
/// Whether the value is `true`.
pub fn FlatObject::boolean(self : FlatObject) -> Bool {
  (self.document.nodes[self.at + TAG] & KIND_MASK) == KIND_TRUE
}

///|
/// The value, when it is a number. `None` for any other value.
pub fn FlatObject::number(self : FlatObject) -> Number? {
  if (self.document.nodes[self.at + TAG] & KIND_MASK) == KIND_NUMBER {
    Some(read_number(self.string()))
  } else {
    None
  }
}

///|
/// The value as a `Double`, when it is a number: what `Number::to_double`
/// gives. NaN for any other value, which no number is.
pub fn FlatObject::double(self : FlatObject) -> Double {
  if (self.document.nodes[self.at + TAG] & KIND_MASK) == KIND_NUMBER {
    let text = self.string()
    let short = short_number(text)
    if short.is_nan() {
      Number::written_back(text).to_double()
    } else {
      short
    }
  } else {
    @double.not_a_number
  }
}

///|
/// The objects of the value, when it is made of objects: `[a, b]`, `{x: 1}`,
/// or the lines nested in `name:`. Empty for any other value, and for `[]`
/// and `{}`.
pub fn FlatObject::objects(self : FlatObject) -> FlatObjects {
  let nodes = self.document.nodes
  let at = self.at
  let to = if (nodes[at + TAG] & KIND_MASK) == KIND_OBJECTS {
    nodes[at + VALUE_FROM]
  } else {
    at + NODE
  }
  { document: self.document, from: at + NODE, to, }
}

///|
/// The lines nested in a line that has its value on it. Empty when there are
/// none, and for `name:`, where they are the value.
pub fn FlatObject::children(self : FlatObject) -> FlatObjects {
  let nodes = self.document.nodes
  let at = self.at
  let from = if (nodes[at + TAG] & KIND_MASK) == KIND_OBJECTS {
    nodes[at + VALUE_FROM]
  } else {
    at + NODE
  }
  { document: self.document, from, to: nodes[at + END], }
}

///|
/// The same document as the tree `parse` gives.
pub fn FlatDocument::to_document(self : FlatDocument) -> Document {
  self.objects().to_array()
}

///|
/// The objects as the tree `parse` gives.
fn FlatObjects::to_array(self : FlatObjects) -> Array[Object] {
  let all : Array[Object] = []
  for rest = self; !rest.is_empty(); rest = rest.rest() {
    let object = rest.head()
    let name = if object.has_name() {
      Some(object.name().to_owned())
    } else {
      None
    }
    let value : Value = match object.kind() {
      String => Raw(String(object.string().to_owned()))
      Boolean => if object.boolean() { true_value } else { false_value }
      Number => Raw(Number(read_number(object.string())))
      Null => null_value
      Objects => Objects(object.objects().to_array())
    }
    let nested = object.children()
    let children = if nested.is_empty() {
      None
    } else {
      Some(nested.to_array())
    }
    all.push({ name, value, children, })
  }
  all
}

///|
/// A document without nodes yet, for the text `text`.
fn FlatDocument::new(text : String) -> FlatDocument {
  {
    text,
    nodes: FixedArray::make(text.length() / 4 + NODE * 4, 0),
    used: 0,
    read_to: 0,
    strings: [],
  }
}

///|
/// Adds a node that has nothing in it, and returns where it starts. `tag` is
/// what its value is and its marks; `name_from` and `name_to` are given by
/// `NodeName`.
fn FlatDocument::add(
  self : FlatDocument,
  tag : Int32,
  name : NodeName,
  value_from : Int32,
  value_to : Int32,
) -> Int32 {
  let at = self.used
  if at + NODE > self.nodes.length() {
    let larger = FixedArray::make(self.room_needed(), 0)
    FixedArray::unsafe_blit(larger, 0, self.nodes, 0, at)
    self.nodes = larger
  }
  let nodes = self.nodes
  nodes[at + TAG] = tag | name.marks
  nodes[at + NAME_FROM] = name.from
  nodes[at + NAME_TO] = name.to
  nodes[at + VALUE_FROM] = value_from
  nodes[at + VALUE_TO] = value_to
  nodes[at + END] = at + NODE
  self.used = at + NODE
  at
}

///|
/// How many numbers `nodes` should have room for, when it is full: enough
/// for the rest of the text, if it goes on as it has so far, and some more.
/// Copying the nodes is slow, so it should not be done often.
fn FlatDocument::room_needed(self : FlatDocument) -> Int32 {
  let double = self.nodes.length() * 2
  if self.read_to <= 0 {
    return double
  }
  let all = self.used.to_double() *
    self.text.length().to_double() /
    self.read_to.to_double()
  // A text can be at most 2^31 units long, and a node is at least 2 units:
  // more numbers than an array can have. Then doubling is all that is left.
  if all > 300000000.0 {
    return double
  }
  let room = all.to_int() + all.to_int() / 8 + NODE * 16
  if room > self.nodes.length() + NODE {
    room
  } else {
    double
  }
}

///|
/// Adds a node whose value is the string `text`, which is not written in the
/// text of the document as it reads.
fn FlatDocument::add_copied(
  self : FlatDocument,
  name : NodeName,
  text : String,
) -> Int32 {
  self.strings.push(text)
  self.add(KIND_STRING | VALUE_COPIED, name, self.strings.length() - 1, 0)
}

///|
/// Says that the objects of the value of the node at `at` end here: the nodes
/// added since are those objects.
fn FlatDocument::end_value(self : FlatDocument, at : Int32) -> Unit {
  self.nodes[at + VALUE_FROM] = self.used
}

///|
/// Says that the node at `at` ends here: the nodes added since are in it.
fn FlatDocument::end_node(self : FlatDocument, at : Int32) -> Unit {
  self.nodes[at + END] = self.used
}

///|
/// The name of a node, as it is kept in it. It is passed around as it is,
/// without being kept anywhere else.
#valtype
priv struct NodeName {
  /// `HAS_NAME` and `NAME_COPIED`, or 0 for no name.
  marks : Int32
  from : Int32
  to : Int32
}

///|
/// No name: `- value`.
let no_name : NodeName = { marks: 0, from: 0, to: 0, }

///|
/// A plain name, which is `from` to `to` of the text.
fn NodeName::plain(from : Int32, to : Int32) -> NodeName {
  { marks: HAS_NAME, from, to, }
}

///|
/// A quoted name, with its escapes read.
fn FlatDocument::quoted_name(self : FlatDocument, text : String) -> NodeName {
  self.strings.push(text)
  { marks: HAS_NAME | NAME_COPIED, from: self.strings.length() - 1, to: 0, }
}

///|
/// What a plain value is, by its whole text, as `read_plain` reads it.
fn plain_kind(text : StringView) -> Int32 {
  match text {
    "true" => KIND_TRUE
    "false" => KIND_FALSE
    "null" => KIND_NULL
    _ => if is_number(text) { KIND_NUMBER } else { KIND_STRING }
  }
}

///|
/// Reads a text that has the form of a number.
fn read_number(text : StringView) -> Number {
  let short = short_number(text)
  if short.is_nan() {
    Number::written_back(text)
  } else {
    Double(short)
  }
}
