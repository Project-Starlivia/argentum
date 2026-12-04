/**
 * @file Argentum grammar for tree-sitter
 * @license MIT
 */

/// <reference types="tree-sitter-cli/dsl" />
// @ts-check

// The words are those of SPEC.md. What a line is, how deep it is, where a
// name ends and how a value on a line is written are told by the scanner
// (src/scanner.c): they depend on the whole line. The scanner reads every
// plain name and value, and what is inside quotes: nothing here is a
// pattern.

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
    $._plain_pair_name,
    $._colon,
    $._dash_object,
    $._dash_value,
    $._line_string,
    $._line_number,
    $._line_boolean,
    $._line_null,
    $._inline_string,
    $._inline_number,
    $._inline_boolean,
    $._inline_null,
    $._line_quote,
    $._line_bracket,
    $._line_brace,
    $._multi_line_open,
    $._value_line,
    $._value_line_start,
    $._value_line_end,
    $._multi_line_close,
    $._open_list,
    $._open_objects,
    $._close_list,
    $._close_objects,
    $._item_object,
    $._item_value,
    $.escape,
    $._quote_end,
    $._error_sentinel,
  ],

  // A line break gets here only before a line that starts with a quoted
  // name. The scanner takes every other one.
  extras: $ => [/\s/, $.comment, $._line_end],

  // Rules that are only a way to write the grammar: they make no node, not
  // even a hidden one.
  inline: $ => [
    $._name,
    $._pair_name,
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
        '!',
      ),
    ),

    // `- ` and an object, or `- ` and a value
    list_object: $ => choice(
      seq(alias($._dash_object, '-'), $.object),
      seq(alias($._dash_value, '-'), $.value_object),
    ),

    value_object: $ => $._value_and_children,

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
        seq($._item_object, $.object),
        seq($._item_value, $.value_object),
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

    // The first character of a value on a line is a token of the scanner.
    // So are an escape and the closing `"`: the text is in no token.
    quoted: $ => seq(
      choice('"', alias($._line_quote, '"')),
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
      choice('[', alias($._line_bracket, '[')),
      optional(seq(
        $._inline_list_object,
        repeat(seq(',', $._inline_list_object)),
      )),
      ']',
    ),

    // What follows `- ` on a line, inside `[…]`: an object or a value.
    _inline_list_object: $ => choice($.pair, $._inline_value),

    inline_objects: $ => seq(
      choice('{', alias($._line_brace, '{')),
      optional(seq($.pair, repeat(seq(',', $.pair)))),
      '}',
    ),

    // `name: value` or `name!` inside brackets
    pair: $ => seq(
      field('name', $._pair_name),
      choice(
        seq(alias($._colon, ':'), field('value', $._inline_value)),
        '!',
      ),
    ),

    _pair_name: $ => choice(
      alias($._plain_pair_name, $.name),
      alias($.pair_name, $.name),
    ),

    pair_name: $ => choice(seq($._plain_pair_name, $._name_tail), $.quoted),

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
