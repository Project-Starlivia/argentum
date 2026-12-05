// Making objects by hand.

///|
test "named: an object with a name" {
  let host = @argentum.Object::named("host", String("localhost"))
  assert_eq(host, {
    name: Some("host"),
    value: String("localhost"),
    children: None,
  })
  assert_eq(@argentum.stringify([host]), "host: localhost\n")
}

///|
test "named: with children" {
  let age = @argentum.Object::named("age", String("young"))
  let user = @argentum.Object::named("user", String("alice"), children=[age])
  assert_eq(user, {
    name: Some("user"),
    value: String("alice"),
    children: Some([age]),
  })
  assert_eq(@argentum.stringify([user]), "user: alice\n\tage: young\n")
}

///|
test "unnamed: an object without a name" {
  let red = @argentum.Object::unnamed(String("red"))
  assert_eq(red, { name: None, value: String("red"), children: None, })
  assert_eq(@argentum.stringify([red]), "- red\n")
}

///|
test "unnamed: with children" {
  let x = @argentum.Object::named("x", String("y"))
  let red = @argentum.Object::unnamed(String("red"), children=[x])
  assert_eq(red, { name: None, value: String("red"), children: Some([x]), })
  assert_eq(@argentum.stringify([red]), "- red\n\tx: y\n")
}
