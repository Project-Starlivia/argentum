/**
 * @file Argentum grammar for tree-sitter
 * @license MIT
 */

/// <reference types="tree-sitter-cli/dsl" />
// @ts-check

// The words are those of SPEC.md. What a line is, how deep it is, where a
// name ends and how a value on a line is written are told by the scanner
// (src/scanner.c): they depend on the whole line. The scanner reads every
// name and value, and every mark: no token is made here. What is here is
// only how the tokens make the tree.

module.exports = grammar({
  name: 'argentum',

  // The order is the order of `TokenType` in src/scanner.c.
  externals: $ => [
    $._line_end,
    $._indent,
    $._dedent,
    $.comment,
    $._plain_name,
    $._name_tail,
    $._plain_inline_name,
    $._colon,
    $._dash_with_name,
    $._dash_without_name,
    $._line_string,
    $._line_number,
    $._line_boolean,
    $._line_null,
    $._inline_string,
    $._inline_number,
    $._inline_boolean,
    $._inline_null,
    $._quote,
    $._bracket,
    $._brace,
    $._multi_line_open,
    $._value_line,
    $._value_line_start,
    $._value_line_end,
    $._multi_line_close,
    $._open_list,
    $._open_objects,
    $._close_list,
    $._close_objects,
    $._line_with_name,
    $._line_without_name,
    $.escape,
    $._quote_end,
    $._bracket_end,
    $._brace_end,
    $._comma,
    $._bang,
    $._error_sentinel,
  ],

  // The scanner passes over whitespace and line breaks.
  extras: $ => [$.comment, $._line_end],

  // Rules that are only a way to write the grammar: they make no node, not
  // even a hidden one.
  inline: $ => [
    $._name,
    $._inline_name,
    $._value_and_children,
    $._nested,
    $._inline_list_object,
  ],

  rules: {
    document: $ => repeat(choice($.object, $.list_object)),

    // `name: value`, `name:`, `name!`
    object: $ => seq(
      field('name', $._name),
      choice(
        seq(alias($._colon, ':'), $._value_and_children),
        seq(alias($._colon, ':'), field('value', $._nested)),
        alias($._bang, '!'),
      ),
    ),

    // `- ` and an object, with a name or without one
    list_object: $ => choice(
      seq(alias($._dash_with_name, '-'), $.object),
      seq(
        alias($._dash_without_name, '-'),
        alias($.object_without_name, $.object),
      ),
    ),

    object_without_name: $ => $._value_and_children,

    // A value, and the lines nested in its line. The lines of brackets over
    // lines are as deep as those, and come before them.
    _value_and_children: $ => choice(
      seq(
        field('value', $._line_value),
        optional(field('children', $._nested)),
      ),
      seq(
        field('value', choice($.bracket_list, $.bracket_objects)),
        optional(field('children', $.nested)),
        $._dedent,
      ),
    ),

    // `[`, the lines in it, and a line with only `]`. Each line is read as
    // what follows `- ` on a line.
    bracket_list: $ => seq(
      alias($._open_list, '['),
      $._indent,
      repeat(choice(
        seq($._line_with_name, $.object),
        seq($._line_without_name, alias($.object_without_name, $.object)),
      )),
      alias($._close_list, ']'),
    ),

    // `{`, the lines in it, and a line with only `}`
    bracket_objects: $ => seq(
      alias($._open_objects, '{'),
      $._indent,
      repeat($.object),
      alias($._close_objects, '}'),
    ),

    // The lines one tab deeper than a line.
    _nested: $ => seq($._indent, $.nested, $._dedent),

    nested: $ => repeat1(choice($.object, $.list_object)),

    // A plain name is one token, and it is the node. A quoted name, and
    // `a!` before a `:`, are nodes with what they are made of in them.
    _name: $ => choice(alias($._plain_name, $.name), $.name),

    name: $ => choice(seq($._plain_name, $._name_tail), $.quoted),

    // A value on a line: told by its first and its last character together.
    _line_value: $ => choice(
      alias($._line_string, $.string),
      alias($._line_number, $.number),
      alias($._line_boolean, $.boolean),
      alias($._line_null, $.null),
      $.quoted,
      $.multi_line_quoted,
      $.inline_list,
      $.inline_objects,
    ),

    // The tokens are the quotes and the escapes: the text is in no token.
    quoted: $ => seq(
      alias($._quote, '"'),
      repeat($.escape),
      alias($._quote_end, '"'),
    ),

    multi_line_quoted: $ => seq(
      alias($._multi_line_open, '"'),
      repeat(choice(alias($._value_line, $.value_line), $.value_line)),
      alias($._multi_line_close, '"'),
    ),

    // A value line that has an escape. One without an escape is one token.
    value_line: $ => seq(
      $._value_line_start,
      repeat1($.escape),
      optional($._value_line_end),
    ),

    inline_list: $ => seq(
      alias($._bracket, '['),
      optional(seq(
        $._inline_list_object,
        repeat(seq(alias($._comma, ','), $._inline_list_object)),
      )),
      alias($._bracket_end, ']'),
    ),

    // What follows `- ` on a line, inside `[…]`: an object with a name, or a
    // value.
    _inline_list_object: $ => choice(alias($.inline_object, $.object), $._inline_value),

    inline_objects: $ => seq(
      alias($._brace, '{'),
      optional(seq(alias($.inline_object, $.object), repeat(seq(alias($._comma, ','), alias($.inline_object, $.object))))),
      alias($._brace_end, '}'),
    ),

    // An object with a name inside brackets: `name: value` or `name!`
    inline_object: $ => seq(
      field('name', $._inline_name),
      choice(
        seq(alias($._colon, ':'), field('value', $._inline_value)),
        alias($._bang, '!'),
      ),
    ),

    _inline_name: $ => choice(
      alias($._plain_inline_name, $.name),
      alias($.inline_name, $.name),
    ),

    inline_name: $ => choice(seq($._plain_inline_name, $._name_tail), $.quoted),

    // A value inside brackets: told by its first character alone.
    _inline_value: $ => choice(
      alias($._inline_number, $.number),
      alias($._inline_boolean, $.boolean),
      alias($._inline_null, $.null),
      alias($._inline_string, $.string),
      $.quoted,
      $.inline_list,
      $.inline_objects,
    ),
  },
});
