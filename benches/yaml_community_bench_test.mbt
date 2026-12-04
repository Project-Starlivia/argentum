// Reading each text with moonbit-community/yaml.

///|
test "records 1000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(records_yaml))
  })
}

///|
test "strings 5000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(strings_plain))
  })
}

///|
test "quoted 5000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(quoted_plain))
  })
}

///|
test "escapes 5000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(escapes_plain))
  })
}

///|
test "numbers 6000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(numbers_plain))
  })
}

///|
test "list 5000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => ignore(try! @yaml_community.Yaml::load_from_string(list_plain)))
}

///|
test "brackets 2000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(brackets_plain))
  })
}

///|
test "named 2000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(named_plain))
  })
}

///|
test "nested 300x16: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(nested_yaml))
  })
}

///|
test "multiline 500x8: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(multiline_yaml))
  })
}

///|
test "commented 3000: yaml (moonbit-community)" (it : @bench.T) {
  it.bench(() => {
    ignore(try! @yaml_community.Yaml::load_from_string(commented_plain))
  })
}
