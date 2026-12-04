/**
 * @file Argentum grammar for tree-sitter
 * @license MIT
 */

/// <reference types="tree-sitter-cli/dsl" />
// @ts-check

// The words are those of SPEC.md. What a line is, how deep it is, where a
// name ends and how a value on a line is written are told by the scanner
// (src/scanner.c): they depend on the whole line.

const HEX = '[0-9a-fA-F]';

// Four hex digits that are not half of a surrogate pair (D800 to DFFF).
const NOT_SURROGATE = `([0-9a-cA-CeEfF]${HEX}{3}|[dD][0-7]${HEX}{2})`;

// 1 to 6 hex digits, up to 10FFFF, and not half of a surrogate pair.
const SCALAR_VALUE = new RegExp([
  `${HEX}{1,3}`,
  NOT_SURROGATE,
  `[1-9a-fA-F]${HEX}{4}`,
  `0${NOT_SURROGATE}`,
  `10${HEX}{4}`,
  `0[1-9a-fA-F]${HEX}{4}`,
  `00${NOT_SURROGATE}`,
].join('|'));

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
    $._multi_line_open,
    $._value_line,
    $._value_text,
    $._multi_line_close,
    $._open_list,
    $._open_objects,
    $._close_list,
    $._close_objects,
    $._item_object,
    $._item_value,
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

    quoted: $ => seq(
      '"',
      repeat(choice($._quoted_text, $.escape)),
      '"',
    ),

    multi_line_quoted: $ => seq(
      alias($._multi_line_open, '"'),
      repeat(choice(alias($._value_line, $.value_line), $.value_line)),
      alias($._multi_line_close, '"'),
    ),

    // A value line that has an escape: what is before the first one, and
    // what is from there on. One without an escape is one token.
    value_line: $ => seq(
      $._value_text,
      repeat1(choice($._quoted_text, $.escape)),
    ),

    _quoted_text: _ => token.immediate(prec(1, /[^"\\\r\n]+/)),

    // `\u{…}` has 1 to 6 hex digits of a Unicode scalar value.
    escape: _ => token.immediate(seq(
      '\\',
      choice(/["\\nt]/, seq('u{', SCALAR_VALUE, '}')),
    )),

    inline_list: $ => seq(
      '[',
      optional(seq(
        $._inline_list_object,
        repeat(seq(',', $._inline_list_object)),
      )),
      ']',
    ),

    // What follows `- ` on a line, inside `[…]`: an object or a value.
    _inline_list_object: $ => choice($.pair, $._inline_value),

    inline_objects: $ => seq(
      '{',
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

    // A plain value goes up to the next `,` or the closing bracket, without
    // the whitespace around it. The longest of these four is taken, so
    // `1 2` and `truer` are strings. Of two that are as long, a word wins
    // over a pattern, and the number over the string: it is written first.
    _inline_number: _ => /-?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][+-]?[0-9]+)?/,

    _inline_boolean: _ => choice('true', 'false'),

    _inline_null: _ => 'null',

    _inline_string: _ => /[^\s,\[\]{}"]([^\r\n,\[\]{}]*[^\s,\[\]{}])?/,
  },
});
