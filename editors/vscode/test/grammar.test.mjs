// What the comparison with the tree-sitter grammar does not say: the names
// of the scopes, and how a text with an error in it is colored.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { tokenize } from './tokens.mjs';

/**
 * The scopes of each part of each line of `text`, without `source.argentum`,
 * the `.argentum` at the end of each, and the parts that are whitespace.
 */
function read(text) {
  return tokenize(text).map(tokens =>
    tokens
      .filter(token => token.text.trim() !== '')
      .map(token => [
        token.text,
        token.scopes.slice(1).map(scope => scope.replace(/\.argentum\b/g, '')).join(' '),
      ]),
  );
}

const NAME = 'support.type.property-name';
const COLON = 'punctuation.separator.key-value';
const DASH = 'punctuation.definition.list-object';
const MULTI = 'string.quoted.double.multi-line';

test('an object, a null object and a comment', () => {
  assert.deepEqual(read('title: Hello world  \nclosed !\n\t# note'), [
    [['title', NAME], [':', COLON], ['Hello world', 'string.unquoted']],
    [['closed', NAME], ['!', 'keyword.operator.null']],
    [
      ['#', 'comment.line.number-sign punctuation.definition.comment'],
      [' note', 'comment.line.number-sign'],
    ],
  ]);
});

test('a plain value is read by its whole text', () => {
  const kinds = text => read(`a: ${text}`)[0][2][1];
  assert.equal(kinds('true'), 'constant.language.boolean');
  assert.equal(kinds('null'), 'constant.language.null');
  assert.equal(kinds('-0.5E-2'), 'constant.numeric');
  for (const text of ['inf', '-inf', 'nan']) {
    assert.equal(kinds(text), 'constant.numeric', text);
  }
  for (const text of [
    'True', '010', '+1', '.5', '1.', '1 2', '12:30', 'nulls',
    'Inf', '+inf', '-nan', 'NaN', 'Infinity', 'infx',
  ]) {
    assert.equal(kinds(text), 'string.unquoted', text);
  }
});

test('a value that merely starts with a quote or a bracket is plain', () => {
  for (const text of ['"yes" he said', '[text](https://example.com)', '{a} b']) {
    assert.deepEqual(read(`a: ${text}`)[0][2], [text, 'string.unquoted']);
  }
});

test('a quoted value, its escapes and an unknown escape', () => {
  assert.deepEqual(read('a: "x\\n\\u{1F600}\\q\\u{D800}"')[0].slice(2), [
    ['"', 'string.quoted.double punctuation.definition.string.begin'],
    ['x', 'string.quoted.double'],
    ['\\n', 'string.quoted.double constant.character.escape'],
    ['\\u{1F600}', 'string.quoted.double constant.character.escape'],
    ['\\q', 'string.quoted.double invalid.illegal.escape'],
    ['\\u', 'string.quoted.double invalid.illegal.escape'],
    ['{D800}', 'string.quoted.double'],
    ['"', 'string.quoted.double punctuation.definition.string.end'],
  ]);
});

test('a quote that is not closed ends with its line', () => {
  assert.deepEqual(read('a: "abc\\"\nb: 1')[1], [
    ['b', NAME], [':', COLON], ['1', 'constant.numeric'],
  ]);
  assert.deepEqual(read('a: ["abc, 1]\nb: 1')[1], [
    ['b', NAME], [':', COLON], ['1', 'constant.numeric'],
  ]);
});

test('what follows `- ` is an object, another `- ` or a value', () => {
  assert.deepEqual(read('- name: 1\n- "a b"!\n- 9:00\n- "todo: buy milk"\n- a b: 1\n- - a\n-\t- k: v\n- -5'), [
    [['-', DASH], ['name', NAME], [':', COLON], ['1', 'constant.numeric']],
    [['-', DASH], ['"a b"', NAME], ['!', 'keyword.operator.null']],
    [['-', DASH], ['9:00', 'string.unquoted']],
    [
      ['-', DASH],
      ['"', 'string.quoted.double punctuation.definition.string.begin'],
      ['todo: buy milk', 'string.quoted.double'],
      ['"', 'string.quoted.double punctuation.definition.string.end'],
    ],
    [['-', DASH], ['a b: 1', 'string.unquoted']],
    [['-', DASH], ['-', DASH], ['a', 'string.unquoted']],
    [['-', DASH], ['-', DASH], ['k', NAME], [':', COLON], ['v', 'string.unquoted']],
    [['-', DASH], ['-5', 'constant.numeric']],
  ]);
});

test('a multi-line quoted value', () => {
  assert.deepEqual(
    read('  a: "\n    name: \\t# no\n\n    " x\n"\n  b: 1'),
    [
      [['a', NAME], [':', COLON], ['"', `${MULTI} punctuation.definition.string.begin`]],
      [['    name: ', MULTI], ['\\t', `${MULTI} constant.character.escape`], ['# no', MULTI]],
      [],
      [['    " x', MULTI]],
      [['"', `${MULTI} punctuation.definition.string.end`]],
      [['b', NAME], [':', COLON], ['1', 'constant.numeric']],
    ],
  );
});

test('a multi-line quoted value of an object without a name', () => {
  assert.deepEqual(read('- "\n\tx: 1\n\t"\n- 2'), [
    [['-', DASH], ['"', `${MULTI} punctuation.definition.string.begin`]],
    [['\tx: 1', MULTI]],
    [['"', `${MULTI} punctuation.definition.string.end`]],
    [['-', DASH], ['2', 'constant.numeric']],
  ]);
});

test('a multi-line quoted value ends only at a line with only `"`, at any column', () => {
  const lines = read('  a: "\n    text\nb: 1\n      " \nc: 2');
  assert.deepEqual(lines[2], [['b: 1', MULTI]]);
  assert.deepEqual(lines[3], [['"', `${MULTI} punctuation.definition.string.end`]]);
  assert.deepEqual(lines[4], [['c', NAME], [':', COLON], ['2', 'constant.numeric']]);
});

test('inline objects: each object is read as a name and a value', () => {
  assert.deepEqual(read('- {a:b: x: y, "c d"!, e !}')[0].slice(1), [
    ['{', 'meta.inline-objects punctuation.definition.inline-objects.begin'],
    ['a:b', `meta.inline-objects ${NAME}`],
    [':', `meta.inline-objects ${COLON}`],
    ['x: y', 'meta.inline-objects string.unquoted'],
    [',', 'meta.inline-objects punctuation.separator.inline-objects'],
    ['"c d"', `meta.inline-objects ${NAME}`],
    ['!', 'meta.inline-objects keyword.operator.null'],
    [',', 'meta.inline-objects punctuation.separator.inline-objects'],
    ['e', `meta.inline-objects ${NAME}`],
    ['!', 'meta.inline-objects keyword.operator.null'],
    ['}', 'meta.inline-objects punctuation.definition.inline-objects.end'],
  ]);
});

test('an inline list: what is exactly an object is a name and a value', () => {
  const LIST = 'meta.inline-list';
  assert.deepEqual(read('- [red, a:b: x: y, "c d"!, e !, 1: [f: 2]]')[0].slice(1), [
    ['[', `${LIST} punctuation.definition.inline-list.begin`],
    ['red', `${LIST} string.unquoted`],
    [',', `${LIST} punctuation.separator.inline-list`],
    ['a:b', `${LIST} ${NAME}`],
    [':', `${LIST} ${COLON}`],
    ['x: y', `${LIST} string.unquoted`],
    [',', `${LIST} punctuation.separator.inline-list`],
    ['"c d"', `${LIST} ${NAME}`],
    ['!', `${LIST} keyword.operator.null`],
    [',', `${LIST} punctuation.separator.inline-list`],
    ['e', `${LIST} ${NAME}`],
    ['!', `${LIST} keyword.operator.null`],
    [',', `${LIST} punctuation.separator.inline-list`],
    ['1', `${LIST} ${NAME}`],
    [':', `${LIST} ${COLON}`],
    ['[', `${LIST} ${LIST} punctuation.definition.inline-list.begin`],
    ['f', `${LIST} ${LIST} ${NAME}`],
    [':', `${LIST} ${LIST} ${COLON}`],
    ['2', `${LIST} ${LIST} constant.numeric`],
    [']', `${LIST} ${LIST} punctuation.definition.inline-list.end`],
    [']', `${LIST} punctuation.definition.inline-list.end`],
  ]);
});

test('an inline list: what is not exactly an object is a value', () => {
  const texts = [
    'http://example.com', '9:00', 'done!x', 'Hello world!', 'a b: c', '- a', ': x', '!',
  ];
  for (const text of texts) {
    assert.deepEqual(read(`a: [${text}]`)[0][3], [text, 'meta.inline-list string.unquoted'], text);
  }
  assert.deepEqual(read('a: ["todo: buy milk"]')[0][4], [
    'todo: buy milk', 'meta.inline-list string.quoted.double',
  ]);
});

test('brackets over lines: a line in `[` is read as what follows `- `', () => {
  const LIST = 'meta.bracket-list';
  assert.deepEqual(read('a: [\n  - x\n    - y\n\n    # c\n    k: 1\n  ]\n  b: 2'), [
    [
      ['a', `${LIST} ${NAME}`],
      [':', `${LIST} ${COLON}`],
      ['[', `${LIST} punctuation.definition.bracket-list.begin`],
    ],
    [['- x', `${LIST} string.unquoted`]],
    // A line nested in a line of the list is a line like any other.
    [['-', `${LIST} ${DASH}`], ['y', `${LIST} string.unquoted`]],
    [],
    [
      ['#', `${LIST} comment.line.number-sign punctuation.definition.comment`],
      [' c', `${LIST} comment.line.number-sign`],
    ],
    [['k', `${LIST} ${NAME}`], [':', `${LIST} ${COLON}`], ['1', `${LIST} constant.numeric`]],
    [[']', `${LIST} punctuation.definition.bracket-list.end`]],
    [['b', NAME], [':', COLON], ['2', 'constant.numeric']],
  ]);
});

test('brackets over lines: `{`, and lines shallower than the line that opens them', () => {
  const LIST = 'meta.bracket-list';
  const lines = read('  a: {\nx: 1\n      }\n  b: [\nc\nd: 1\n  e\n    ]\n  f');
  assert.deepEqual(lines[0][2], ['{', 'punctuation.definition.bracket-objects.begin']);
  assert.deepEqual(lines[2], [['}', 'punctuation.definition.bracket-objects.end']]);
  // No line ends the brackets but the one with only `]`.
  assert.deepEqual(lines[4], [['c', `${LIST} string.unquoted`]]);
  assert.deepEqual(lines[5], [
    ['d', `${LIST} ${NAME}`], [':', `${LIST} ${COLON}`], ['1', `${LIST} constant.numeric`],
  ]);
  // A line nested in a line of the list is a line like any other: this one
  // is not an object, and has no color.
  assert.deepEqual(lines[6], [['  e', LIST]]);
  assert.deepEqual(lines[7], [[']', `${LIST} punctuation.definition.bracket-list.end`]]);
  assert.deepEqual(lines[8], [['  f', '']]);
});

test('brackets over lines inside one another', () => {
  const LIST = 'meta.bracket-list';
  const lines = read('a: [\n  x: [\n    1\n      ]\n  y\n  ]\nb: 2');
  assert.deepEqual(lines[3], [[']', `${LIST} ${LIST} punctuation.definition.bracket-list.end`]]);
  assert.deepEqual(lines[4], [['y', `${LIST} string.unquoted`]]);
  assert.deepEqual(lines[5], [[']', `${LIST} punctuation.definition.bracket-list.end`]]);
  assert.deepEqual(lines[6], [['b', NAME], [':', COLON], ['2', 'constant.numeric']]);
});

test('indentation is spaces, tabs, or both', () => {
  for (const indentation of ['  ', '\t', ' \t ', '      ']) {
    assert.deepEqual(read(`${indentation}a: 1\n${indentation}- b\n${indentation}# c`), [
      [['a', NAME], [':', COLON], ['1', 'constant.numeric']],
      [['-', DASH], ['b', 'string.unquoted']],
      [
        ['#', 'comment.line.number-sign punctuation.definition.comment'],
        [' c', 'comment.line.number-sign'],
      ],
    ], JSON.stringify(indentation));
  }
});

test('a line that is not an object has no color', () => {
  for (const line of ['a b: 1', 'name:value', '-red', '{a: 1}']) {
    assert.deepEqual(read(line)[0], [[line, '']], line);
  }
});

test('whitespace is space and tab only', () => {
  // U+3000 is not whitespace: it is part of the name, and of the value.
  assert.deepEqual(read('a　b: 1　')[0], [
    ['a　b', NAME], [':', COLON], ['1　', 'string.unquoted'],
  ]);
});
