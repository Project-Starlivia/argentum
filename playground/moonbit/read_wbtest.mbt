// What is expected here is written by hand, from SPEC.md.

///|
test "an object with a value and children" {
  json_inspect(@json.parse(read("item: apple\n\tcount: 3\n")), content={
    "document": [
      {
        "name": "item",
        "value": { "kind": "string", "value": "apple" },
        "children": [
          {
            "name": "count",
            "value": { "kind": "number", "value": "3" },
            "children": null,
          },
        ],
      },
    ],
  })
}

///|
test "nested lines, an object without a name, and values in brackets" {
  json_inspect(
    @json.parse(read("tags:\n\t- red\n\t- on: true\n- [a, {x!}]\n")),
    content={
      "document": [
        {
          "name": "tags",
          "value": {
            "kind": "objects",
            "of": [
              {
                "name": null,
                "value": { "kind": "string", "value": "red" },
                "children": null,
              },
              {
                "name": "on",
                "value": { "kind": "boolean", "value": true },
                "children": null,
              },
            ],
          },
          "children": null,
        },
        {
          "name": null,
          "value": {
            "kind": "objects",
            "of": [
              {
                "name": null,
                "value": { "kind": "string", "value": "a" },
                "children": null,
              },
              {
                "name": null,
                "value": {
                  "kind": "objects",
                  "of": [
                    {
                      "name": "x",
                      "value": { "kind": "null" },
                      "children": null,
                    },
                  ],
                },
                "children": null,
              },
            ],
          },
          "children": null,
        },
      ],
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
