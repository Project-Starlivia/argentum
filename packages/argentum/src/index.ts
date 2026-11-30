/** A node of the tree. A list item is a node without a name. */
export interface Node {
	name?: string
	value?: string
	/** Named child nodes. Never present together with `list`. */
	children?: Node[]
	/** List items. Never present together with `children`. */
	list?: Node[]
	line: number
}

/** The top level of a file: named nodes or a list. An empty file has `children: []`. */
export interface Root {
	children?: Node[]
	list?: Node[]
}

export type ErrorCode =
	| 'bad-utf8'
	| 'bad-char'
	| 'space'
	| 'value-indent'
	| 'too-deep'
	| 'not-a-node'
	| 'no-space'
	| 'no-children'
	| 'after-bang'
	| 'child-of-empty'
	| 'empty-item'
	| 'mixed'
	| 'unclosed-quote'
	| 'bare-quote'
	| 'bad-escape'
	| 'list-empty-item'
	| 'list-bracket'
	| 'list-junk'
	| 'child-of-list'

export class ArgentumError extends Error {
	code: ErrorCode
	line: number
	constructor(code: ErrorCode, line: number, message: string) {
		super(`line ${line}: ${message}`)
		this.name = 'ArgentumError'
		this.code = code
		this.line = line
	}
}

interface Frame {
	node: Root | Node
	depth: number
	line: number
	needsChildren: boolean
	bang: boolean
	inline: boolean
}

/** The node whose value may still be continued by value lines. */
interface Current {
	frame: Frame
	first: string | null
	width: number
	lines: { text: string; line: number }[]
	open: boolean
	blanks: number
}

const fail = (code: ErrorCode, line: number, message: string): never => {
	throw new ArgentumError(code, line, message)
}

export function parse(input: string | Uint8Array): Root {
	const lines = (typeof input === 'string' ? input : decode(input)).split('\n')
	if (lines[0].charCodeAt(0) === 0xfeff) lines[0] = lines[0].slice(1)

	const root: Root = {}
	const stack: Frame[] = [{ node: root, depth: -1, line: 0, needsChildren: false, bang: false, inline: false }]
	let cur: Current | null = null

	for (let i = 0; i < lines.length; i++) {
		const line = i + 1
		let raw = lines[i]
		if (raw.endsWith('\r')) raw = raw.slice(0, -1)
		checkChars(raw, line)
		const text = raw.replace(/[ \t]+$/, '')

		if (text === '') {
			if (cur && cur.open && cur.first !== null) cur.blanks++
			continue
		}

		let depth = 0
		while (text[depth] === '\t') depth++
		const rest = text.slice(depth)

		if (cur && cur.open && cur.first !== null && depth === cur.frame.depth && rest[0] === ' ') {
			let spaces = 0
			while (rest[spaces] === ' ') spaces++
			if (spaces < cur.width) {
				fail('value-indent', line, `a value line needs ${cur.width} spaces to align with the value`)
			}
			for (; cur.blanks > 0; cur.blanks--) cur.lines.push({ text: '', line })
			cur.lines.push({ text: rest.slice(cur.width), line })
			continue
		}

		if (rest[0] === '#') {
			if (cur) cur.open = false
			continue
		}

		if (cur) finish(cur)
		if (rest[0] === ' ') fail('space', line, 'indentation must be tabs; spaces are only for aligning value lines')
		const prevDepth: number = cur ? cur.frame.depth : -1
		if (depth > prevDepth + 1) fail('too-deep', line, 'a node can be at most one tab deeper than the previous node')

		const form = readForm(rest, line)

		while (stack[stack.length - 1].depth >= depth) close(stack.pop()!)
		const parent = stack[stack.length - 1]
		if (parent.bang) fail('child-of-empty', line, '`name!` cannot have children')
		if (parent.inline) fail('child-of-list', line, 'a node with a value list cannot have other children')

		const node: Node = form.item ? { line } : { name: form.name, line }
		if (form.item) {
			if (parent.node.children) fail('mixed', line, 'list items and named nodes cannot be mixed')
			;(parent.node.list ??= []).push(node)
		} else {
			if (parent.node.list) fail('mixed', line, 'list items and named nodes cannot be mixed')
			;(parent.node.children ??= []).push(node)
		}

		const frame: Frame = {
			node,
			depth,
			line,
			needsChildren: form.first === null && !form.bang,
			bang: form.bang,
			inline: false,
		}
		stack.push(frame)
		cur = { frame, first: form.first, width: form.width, lines: [], open: true, blanks: 0 }
	}

	if (cur) finish(cur)
	while (stack.length > 1) close(stack.pop()!)
	if (!root.children && !root.list) root.children = []
	return root
}

function decode(bytes: Uint8Array): string {
	const decoder = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true })
	const parts: string[] = []
	let start = 0
	let line = 1
	for (let i = 0; i <= bytes.length; i++) {
		if (i < bytes.length && bytes[i] !== 0x0a) continue
		try {
			parts.push(decoder.decode(bytes.subarray(start, i)))
		} catch {
			fail('bad-utf8', line, 'invalid UTF-8')
		}
		start = i + 1
		line++
	}
	return parts.join('\n')
}

function checkChars(text: string, line: number): void {
	for (let i = 0; i < text.length; i++) {
		const c = text.charCodeAt(i)
		if ((c < 0x20 && c !== 0x09) || c === 0x7f) {
			fail('bad-char', line, `control character U+${c.toString(16).toUpperCase().padStart(4, '0')}; write it as \\u{…} inside quotes`)
		}
		if (c >= 0xd800 && c <= 0xdfff) {
			const next = text.charCodeAt(i + 1)
			if (c <= 0xdbff && next >= 0xdc00 && next <= 0xdfff) i++
			else fail('bad-utf8', line, 'invalid UTF-8')
		}
	}
}

interface Form {
	item: boolean
	name?: string
	first: string | null
	width: number
	bang: boolean
}

function readForm(rest: string, line: number): Form {
	if (rest[0] === '-') {
		if (rest === '-' || rest === '-!') fail('empty-item', line, 'a list item needs a value after `- `')
		if (rest[1] !== ' ') fail('no-space', line, '`-` must be followed by a space')
		return { item: true, first: rest.slice(2).replace(/^[ \t]+/, ''), width: 2, bang: false }
	}
	const m = /^([a-z][a-z0-9-]*)(.*)$/s.exec(rest)
	if (!m) return fail('not-a-node', line, 'expected `name: value`, `name:`, `name!`, or `- value`')
	const name = m[1]
	const after = m[2]
	if (after === '!') return { item: false, name, first: null, width: 0, bang: true }
	if (after[0] === '!') fail('after-bang', line, 'nothing can follow `name!`')
	if (after[0] !== ':') fail('not-a-node', line, 'expected `:` or `!` after the name')
	if (after.length === 1) return { item: false, name, first: null, width: 0, bang: false }
	if (after[1] !== ' ') fail('no-space', line, '`:` must be followed by a space')
	return { item: false, name, first: after.slice(2).replace(/^[ \t]+/, ''), width: name.length + 2, bang: false }
}

function close(frame: Frame): void {
	const node = frame.node
	if (frame.needsChildren && !node.children && !node.list) {
		fail('no-children', frame.line, '`name:` needs children; write `name!` if there is nothing')
	}
}

/** Decides how the value of a node is read, once all of its value lines are known. */
function finish(cur: Current): void {
	const { first, lines } = cur
	const node = cur.frame.node as Node
	cur.first = null
	if (first === null) return

	if (lines.length === 0) {
		if (first === '"') fail('unclosed-quote', node.line, 'unclosed quote')
		if (first.length >= 2 && first.startsWith('"') && first.endsWith('"')) {
			node.value = unescape(first.slice(1, -1), node.line, true)
		} else if (first.startsWith('[') && first.endsWith(']')) {
			const end = readList(first, 0, node, node.line)
			if (end !== first.length) fail('list-bracket', node.line, 'unquoted `[` or `]` in a value list; quote the text')
			cur.frame.inline = true
		} else {
			node.value = first
		}
		return
	}

	if (first === '"') {
		const last = lines[lines.length - 1]
		if (last.text !== '"') fail('unclosed-quote', last.line, 'the closing `"` must be on its own line')
		node.value = lines
			.slice(0, -1)
			.map((l) => unescape(l.text, l.line, false))
			.join('\n')
		return
	}

	node.value = [first, ...lines.map((l) => l.text)].join('\n')
}

function unescape(text: string, line: number, closing: boolean): string {
	let out = ''
	for (let i = 0; i < text.length; i++) {
		const c = text[i]
		if (c === '"') fail('bare-quote', line, 'a `"` inside quotes must be written `\\"`')
		if (c !== '\\') {
			out += c
			continue
		}
		const e = text[++i]
		if (e === undefined && closing) fail('unclosed-quote', line, 'the closing `"` is escaped')
		if (e === '\\' || e === '"') out += e
		else if (e === 'n') out += '\n'
		else if (e === 't') out += '\t'
		else if (e === 'u') {
			const m = /^\{([0-9a-fA-F]{1,6})\}/.exec(text.slice(i + 1))
			const code = m ? parseInt(m[1], 16) : -1
			if (!m || code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff)) {
				fail('bad-escape', line, 'expected `\\u{…}` with a Unicode scalar value in 1 to 6 hex digits')
			}
			out += String.fromCodePoint(code)
			i += m![0].length
		} else {
			fail('bad-escape', line, `unknown escape \`\\${e ?? ''}\`; the escapes are \\\\ \\" \\n \\t \\u{…}`)
		}
	}
	return out
}

/** Reads a value list starting at `s[i] === '['` into `target.list`. Returns the index after its `]`. */
function readList(s: string, i: number, target: Node, line: number): number {
	const items: Node[] = (target.list = [])
	const skip = () => {
		while (s[i] === ' ' || s[i] === '\t') i++
	}
	i++
	skip()
	if (s[i] === ']') return i + 1
	for (;;) {
		skip()
		const item: Node = { line }
		if (s[i] === '"') {
			let j = i + 1
			while (j < s.length && s[j] !== '"') j += s[j] === '\\' ? 2 : 1
			if (j >= s.length) fail('unclosed-quote', line, 'unclosed quote in a value list')
			item.value = unescape(s.slice(i + 1, j), line, false)
			i = j + 1
		} else if (s[i] === '[') {
			i = readList(s, i, item, line)
		} else {
			const start = i
			while (i < s.length && s[i] !== ',' && s[i] !== ']') {
				if (s[i] === '[') fail('list-bracket', line, 'unquoted `[` in a value list item; quote the item')
				i++
			}
			const text = s.slice(start, i).replace(/[ \t]+$/, '')
			if (text === '') fail('list-empty-item', line, 'empty item in a value list; write `""` for an empty string')
			item.value = text
		}
		items.push(item)
		skip()
		if (s[i] === ',') i++
		else if (s[i] === ']') return i + 1
		else if (i >= s.length) fail('list-bracket', line, 'a value list is not closed')
		else fail('list-junk', line, 'only `,` or `]` can follow a quoted item or a nested list')
	}
}
