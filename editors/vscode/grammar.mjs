// The TextMate grammar of Argentum, written from SPEC.md with the words of
// the SPEC. It writes syntaxes/argentum.tmLanguage.json:
//
//     npm run generate
//
// A TextMate grammar reads one line at a time with regular expressions, so
// each line is told by a pattern that looks at the whole line: what the line
// is, where its name ends, and how its value is written. The only things
// kept from one line to the next are an open multi-line quoted value, and
// `[` open over lines with the line of the list that is being read.
//
// A column cannot be counted with a regular expression. Where one line has
// to be deeper than another, it has to start with the whitespace of that
// line and more: a tab and two spaces are not the same here.
//
// It only colors. A line that is not an object, a list object or a comment
// gets no color, and most errors are not marked.

import { writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

// "Whitespace" is space and tab, and nothing else.
const WS = '[ \\t]';
// A character that is not whitespace, and not a line break.
const NW = '[^ \\t\\r\\n]';
// Only whitespace is left on the line.
const END = `(?=${WS}*$)`;

const HEX = '[0-9a-fA-F]';
// Four hex digits of a Unicode scalar value: not D800 to DFFF.
const NOT_SURROGATE = `(?:[0-9a-cA-CeEfF]${HEX}{3}|[dD][0-7]${HEX}{2})`;
// 1 to 6 hex digits of a Unicode scalar value: up to 10FFFF, and not D800 to DFFF.
const SCALAR_VALUE = [
  `${HEX}{1,3}`,
  NOT_SURROGATE,
  `[1-9a-fA-F]${HEX}{4}`,
  `0${NOT_SURROGATE}`,
  `10${HEX}{4}`,
  `0[1-9a-fA-F]${HEX}{4}`,
  `00${NOT_SURROGATE}`,
].map(digits => `${digits}\\}`).join('|');
const ESCAPE = `\\\\(?:["\\\\nt]|u\\{(?:${SCALAR_VALUE}))`;

// A quoted name with every escape well formed: what follows `- ` is an
// object only then.
const QUOTED_STRICT = `"(?:[^"\\\\\\r\\n]|${ESCAPE})*"`;
// A quoted name at the start of a line. An unknown escape in it is an error,
// and it is still colored as a name.
const QUOTED_LOOSE = `"(?:[^"\\\\\\r\\n]|\\\\.)*"`;

// A plain name is taken up to its end: the first `:` that whitespace or the
// end of the line follows, or the whitespace before it.
const PLAIN = `${NW}+?`;
// At the start of a line a plain name does not start with `"`, `[` or `{`;
// `#` there is a comment, and `- ` a list object.
const PLAIN_AT_START = `(?!["\\[{#]|-(?:${WS}|$))${PLAIN}`;
// After `- ` only the three are left out.
const PLAIN_AFTER_DASH = `(?!["\\[{])${PLAIN}`;
// Inside `{…}` and `[…]` a plain name has no `,` and no bracket in it
// either.
const PLAIN_INLINE = `[^ \\t\\r\\n,\\[\\]{}"][^ \\t\\r\\n,\\[\\]{}]*?`;

const NUMBER =
  '(?:-?(?:0|[1-9][0-9]*)(?:\\.[0-9]+)?(?:[eE][+-]?[0-9]+)?|-?inf|nan)';

const scope = name => ({ name: `${name}.argentum` });

const DASH = scope('punctuation.definition.list-object');
// `- `, and each `- ` after it: `- - a` is a list in a list.
const DASHES = `-(?:${WS}+-)*`;
const DASHES_SCOPE = { patterns: [{ match: '-', ...DASH }] };
const COLON = scope('punctuation.separator.key-value');
const BANG = scope('keyword.operator.null');
const PLAIN_NAME = scope('support.type.property-name');
const QUOTED_NAME = {
  ...scope('support.type.property-name'),
  patterns: [{ include: '#escape' }],
};

// The start of a line that has a name, and the captures of its parts. The
// indentation is capture 1. `kind` says what the line is:
// - 'line': a line that starts with its name;
// - 'dash': a list object, `- ` once or more and then the name;
// - 'list': a line in `[`, read as what follows `- `. It starts where the
//   pattern before it ended (`\G`), which is the start of the line.
function named(kind, quoted) {
  const name = quoted
    ? (kind === 'line' ? QUOTED_LOOSE : QUOTED_STRICT)
    : (kind === 'line' ? PLAIN_AT_START : PLAIN_AFTER_DASH);
  const start = {
    line: `^(${WS}*)(${name})`,
    dash: `^(${WS}*)(${DASHES})${WS}+(${name})`,
    list: `\\G(${WS}*)(${name})`,
  }[kind];
  const captures = kind === 'dash'
    ? { 2: DASHES_SCOPE, 3: quoted ? QUOTED_NAME : PLAIN_NAME }
    : { 2: quoted ? QUOTED_NAME : PLAIN_NAME };
  return { start, captures, next: kind === 'dash' ? 4 : 3 };
}

// The start of a line that has a value and no name: `- ` for a list object,
// and nothing for a line in `[`. The indentation is capture 1.
const unnamed = kind => kind === 'dash'
  ? { start: `^(${WS}*)(${DASHES})${WS}+`, captures: { 2: DASHES_SCOPE }, next: 3 }
  : { start: `\\G(${WS}*)`, captures: {}, next: 2 };

// `name: "` and `- "`: the lines that follow belong to the value, up to
// the first line that is whitespace and then only `"`, at any column.
function multiLine(begin, beginCaptures) {
  return {
    begin,
    beginCaptures,
    end: `^${WS}*(")${END}`,
    endCaptures: {
      1: {
        name: 'string.quoted.double.multi-line.argentum punctuation.definition.string.end.argentum',
      },
    },
    contentName: 'string.quoted.double.multi-line.argentum',
    patterns: [{ include: '#escape' }],
  };
}

const OPEN = {
  name: 'string.quoted.double.multi-line.argentum punctuation.definition.string.begin.argentum',
};

// `name: [` and `- [`: the lines that follow are in the brackets, up to a
// line with only `]`, at any column.
function bracketList(begin, beginCaptures) {
  return {
    ...scope('meta.bracket-list'),
    begin,
    beginCaptures,
    end: `^${WS}*(\\])${END}`,
    endCaptures: { 1: scope('punctuation.definition.bracket-list.end') },
    patterns: [{ include: '#comment' }, { include: '#list-lines' }],
  };
}

const OPEN_LIST = scope('punctuation.definition.bracket-list.begin');

// What a line can be, for one way to start it. A line with a name comes
// before a line with only a value: what is not exactly an object is a value.
function lines(kind) {
  const withName = [false, true].map(quoted => named(kind, quoted));
  const withValue = kind === 'line' ? [] : [unnamed(kind)];
  // What opens a value over lines is written after `name: `, or alone.
  const opens = (open, rule, scopeOfOpen) => [
    ...withName.map(({ start, captures, next }) => rule(
      `${start}${WS}*(:)${WS}+(${open})${END}`,
      { ...captures, [next]: COLON, [next + 1]: scopeOfOpen },
    )),
    ...withValue.map(({ start, captures, next }) => rule(
      `${start}(${open})${END}`,
      { ...captures, [next]: scopeOfOpen },
    )),
  ];
  return [
    ...opens('"', multiLine, OPEN),
    ...opens('\\[', bracketList, OPEN_LIST),
    // `name: value` and `name:`. The value is read from where this ends.
    ...withName.map(({ start, captures, next }) => ({
      begin: `${start}${WS}*(:)(?:${WS}+|$)`,
      beginCaptures: { ...captures, [next]: COLON },
      end: '$',
      patterns: [{ include: '#line-value' }],
    })),
    // `name!`
    ...withName.map(({ start, captures, next }) => ({
      match: `${start}${WS}*(!)${END}`,
      captures: { ...captures, [next]: BANG },
    })),
    // `- value`: what is not exactly an object.
    ...(kind === 'dash' ? withValue : []).map(({ start, captures }) => ({
      begin: `${start}(?=${NW})`,
      beginCaptures: captures,
      end: '$',
      patterns: [{ include: '#line-value' }],
    })),
  ];
}

// A line in `[`, and the lines nested in it, which are deeper: they are
// read as lines. Blank lines and comments do not end it, and the line that
// closes the brackets does. The indentation of the line is capture 1 of
// `begin`. The end is looked for on the lines after the first: `\G` is
// only on that one.
const listLine = (begin, patterns) => ({
  begin,
  end: `(?!\\G)^(?:(?!\\1${WS}|${WS}*$|${WS}*#)|(?=${WS}*\\]${END}))`,
  patterns: [{ include: '#comment' }, ...patterns, { include: '$self' }],
});

// The line itself is read as what follows `- `. A line with a name, or one
// that opens a value over lines, is read by a pattern that starts where
// the line starts (`\G`): it reads no nested line as the line of a list,
// because that could only be a line the patterns for lines read the same
// way. A line with any other value is taken from its indentation on, so
// that `\G` is not at the start of a nested line.
const LINE_WITH_NAME =
  `(?:${QUOTED_STRICT}|${PLAIN_AFTER_DASH})${WS}*(?::(?:${WS}|$)|!${END})`;
const listLines = {
  patterns: [
    listLine(`^(?=(${WS}*)(?:${LINE_WITH_NAME}|["\\[]${END}))`, lines('list')),
    listLine(`^(${WS}*)(?=${NW})`, [{ include: '#line-value' }]),
  ],
};

// The `}` that closes `{` over lines: a line with only `}`.
const closeObjects = {
  match: `^${WS}*(\\})${END}`,
  captures: { 1: scope('punctuation.definition.bracket-objects.end') },
};

const comment = {
  match: `^${WS}*((#).*)$`,
  captures: {
    1: scope('comment.line.number-sign'),
    2: scope('punctuation.definition.comment'),
  },
};

// A quoted value, from its `"` to the `"` that `closes` matches.
const quoted = (begin, closes) => ({
  ...scope('string.quoted.double'),
  begin,
  beginCaptures: { 0: scope('punctuation.definition.string.begin') },
  end: `(")${closes}|$`,
  endCaptures: { 1: scope('punctuation.definition.string.end') },
  patterns: [{ include: '#escape' }],
});

// `name: value` inside brackets: a name, and a value up to the next `,` or
// closing bracket.
const inlineObject = name => ({
  begin: `(${name})${WS}*(:)(?=${WS})`,
  beginCaptures: {
    1: name === PLAIN_INLINE ? PLAIN_NAME : QUOTED_NAME,
    2: COLON,
  },
  end: '(?=[,\\]}])|$',
  patterns: [{ include: '#inline-value' }],
});

// `name!` inside brackets
const nullInlineObject = name => ({
  match: `(${name})${WS}*(!)(?=${WS}*[,\\]}])`,
  captures: {
    1: name === PLAIN_INLINE ? PLAIN_NAME : QUOTED_NAME,
    2: BANG,
  },
});

const inlineObjectRules = [
  inlineObject(QUOTED_LOOSE),
  nullInlineObject(QUOTED_LOOSE),
  inlineObject(PLAIN_INLINE),
  nullInlineObject(PLAIN_INLINE),
];

// Each part of `[…]` is read as what follows `- ` on a line: an object if
// it is exactly one, and a value otherwise. A value is taken whole, so a
// name is only found where a part starts.
const inlineList = begin => ({
  ...scope('meta.inline-list'),
  begin,
  beginCaptures: { 0: scope('punctuation.definition.inline-list.begin') },
  end: '\\]|$',
  endCaptures: { 0: scope('punctuation.definition.inline-list.end') },
  patterns: [
    { match: ',', ...scope('punctuation.separator.inline-list') },
    ...inlineObjectRules,
    { include: '#inline-value' },
  ],
});

const inlineObjects = begin => ({
  ...scope('meta.inline-objects'),
  begin,
  beginCaptures: { 0: scope('punctuation.definition.inline-objects.begin') },
  end: '\\}|$',
  endCaptures: { 0: scope('punctuation.definition.inline-objects.end') },
  patterns: [
    { match: ',', ...scope('punctuation.separator.inline-objects') },
    ...inlineObjectRules,
  ],
});

// A plain value inside brackets ends before the next `,` or bracket.
const INLINE_END = `(?=${WS}*(?:[,\\]}]|$))`;

const grammar = {
  $schema: 'https://raw.githubusercontent.com/martinring/tmlanguage/master/tmlanguage.json',
  name: 'Argentum',
  scopeName: 'source.argentum',
  fileTypes: ['ag'],
  patterns: [
    { include: '#comment' },
    ...lines('line'),
    ...lines('dash'),
    closeObjects,
  ],
  repository: {
    comment,
    'list-lines': listLines,
    // A value on a line: told by its first and its last character together.
    // `\G` is where the value starts.
    'line-value': {
      patterns: [
        quoted(`\\G"(?=.*"${WS}*$)`, END),
        inlineList(`\\G\\[(?=.*\\]${WS}*$)`),
        inlineObjects(`\\G\\{(?=.*\\}${WS}*$)`),
        // `{` alone opens brackets over lines. The lines in them are read
        // as lines.
        {
          match: `\\G\\{${END}`,
          ...scope('punctuation.definition.bracket-objects.begin'),
        },
        { match: `\\G(?:true|false)${END}`, ...scope('constant.language.boolean') },
        { match: `\\Gnull${END}`, ...scope('constant.language.null') },
        { match: `\\G${NUMBER}${END}`, ...scope('constant.numeric') },
        { match: `\\G${NW}.*?${END}`, ...scope('string.unquoted') },
      ],
    },
    // A value inside brackets: told by its first character alone.
    'inline-value': {
      patterns: [
        quoted('"', ''),
        inlineList('\\['),
        inlineObjects('\\{'),
        { match: `(?:true|false)${INLINE_END}`, ...scope('constant.language.boolean') },
        { match: `null${INLINE_END}`, ...scope('constant.language.null') },
        { match: `${NUMBER}${INLINE_END}`, ...scope('constant.numeric') },
        {
          match: '[^ \\t\\r\\n,\\[\\]{}"](?:[^\\r\\n,\\[\\]{}]*[^ \\t\\r\\n,\\[\\]{}])?',
          ...scope('string.unquoted'),
        },
      ],
    },
    escape: {
      patterns: [
        { match: ESCAPE, ...scope('constant.character.escape') },
        { match: '\\\\.?', ...scope('invalid.illegal.escape') },
      ],
    },
  },
};

const path = fileURLToPath(new URL('./syntaxes/argentum.tmLanguage.json', import.meta.url));
writeFileSync(path, JSON.stringify(grammar, null, 2) + '\n');
