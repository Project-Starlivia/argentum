// Looking at what is in an object.

///|
test "children: the lines nested in a line that has a value" {
  guard @argentum.parse("user: alice\n\tage: 30\n\t- a") is [user] else {
    fail("expected one object")
  }
  let names = user.children().map(child => child.name)
  assert_eq(names, [Some("age"), None])
}

///|
test "children: none when nothing is nested" {
  guard @argentum.parse("user: alice") is [user] else {
    fail("expected one object")
  }
  assert_eq(user.children(), [])
}

///|
test "children: the lines nested in `name:` are its value, not its children" {
  guard @argentum.parse("user:\n\tage: 30") is [user] else {
    fail("expected one object")
  }
  assert_eq(user.children(), [])
}
