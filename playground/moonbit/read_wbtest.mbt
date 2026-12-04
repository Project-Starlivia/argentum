// What is expected here is written by hand, from SPEC.md.

///|
test "an object with a value and children" {
  json_inspect(@json.parse(read("item: apple\n\tcount: 3\n")), content={
    "document": [
      {
        "kind": "object",
        "list": false,
        "name": "item",
        "value": { "kind": "string", "value": "apple" },
        "children": {
          "kind": "nested objects",
          "of": [
            {
              "kind": "object",
              "list": false,
              "name": "count",
              "value": { "kind": "number", "value": "3" },
              "children": null,
            },
          ],
        },
      },
    ],
    "written": "item: apple\n\tcount: 3\n",
  })
}

///|
test "a nested list, a value object, and inline values" {
  json_inspect(
    @json.parse(read("tags:\n\t- red\n\t- on: true\n- [a, {x!}]\n")),
    content={
      "document": [
        {
          "kind": "object",
          "list": false,
          "name": "tags",
          "value": {
            "kind": "nested list",
            "of": [
              {
                "kind": "value object",
                "value": { "kind": "string", "value": "red" },
                "children": null,
              },
              {
                "kind": "object",
                "list": true,
                "name": "on",
                "value": { "kind": "boolean", "value": true },
                "children": null,
              },
            ],
          },
          "children": null,
        },
        {
          "kind": "value object",
          "value": {
            "kind": "inline list",
            "of": [
              { "kind": "string", "value": "a" },
              {
                "kind": "inline objects",
                "of": [
                  { "kind": "pair", "name": "x", "value": { "kind": "null" } },
                ],
              },
            ],
          },
          "children": null,
        },
      ],
      "written": "tags:\n\t- red\n\t- on: true\n\n- [a, {x!}]\n",
    },
  )
}

///|
test "an error" {
  json_inspect(@json.parse(read("a: 1\nname:value\n")), content={
    "error": {
      "code": "no-space",
      "message": "no whitespace after `:`",
      "help": "write `name: value`",
      "start": { "line": 2, "column": 6 },
      "end": { "line": 2, "column": 7 },
      "rendered": "error[no-space]: no whitespace after `:`\n --> 2:6\n  |\n2 | name:value\n  |      ^\n  = help: write `name: value`\n",
    },
  })
}
