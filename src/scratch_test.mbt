// Strings that are not written as they read are put together in one place.
// One of them must not show in the next.

///|
/// The string values of the objects of a text, in order.
fn string_values(text : String) -> Array[String] raise {
  let values = []
  for object in @argentum.parse(text) {
    if object.value is String(value) {
      values.push(value)
    }
  }
  values
}

///|
/// Whether a text is not well formed.
fn fails(text : String) -> Bool {
  try @argentum.parse(text) catch {
    _ => true
  } noraise {
    _ => false
  }
}

///|
test "strings that are put together do not run into each other" {
  let text =
    #|a: "1\t2"
    #|b: "
    #|	one
    #|	two\\
    #|	"
    #|c: "3\n4"
    #|"d\te": "5\\6"
  assert_eq(string_values(text), ["1\t2", "one\ntwo\\", "3\n4", "5\\6"])
  assert_true(@argentum.parse(text)[3].name is Some("d\te"))
}

///|
test "inside brackets, each string is put together alone" {
  let text =
    #|- ["1\t2", "3\\4", "a\tb": "5\n6"]
  guard @argentum.parse(text) is [{ value: Objects(inside), .. }] else {
    fail("not one list")
  }
  assert_true(
    inside
    is [
      { name: None, value: String("1\t2"), .. },
      { name: None, value: String("3\\4"), .. },
      { name: Some("a\tb"), value: String("5\n6"), .. },
    ],
  )
}

///|
test "a short string after a long one that was put together" {
  let long = "x".repeat(5000)
  let text = "a: \"\\t" +
    long +
    "\"\nb: \"\\n\"\nc: \"\n\t" +
    long +
    "\n\t\\t\n\t\"\nd: \"\\\\\""
  assert_eq(string_values(text), ["\t" + long, "\n", long + "\n\t", "\\"])
}

///|
test "a string after one that failed half-way is read alone" {
  // An escape that is not one, after a part that was already put together.
  assert_true(fails("a: \"half\\twritten \\q\""))
  assert_eq(string_values("a: \"x\\ty\""), ["x\ty"])
  // A value over lines that is never closed.
  assert_true(fails("a: \"\n\thalf\\t\n\tnot closed"))
  assert_eq(string_values("a: \"\n\tx\n\t\""), ["x"])
}
