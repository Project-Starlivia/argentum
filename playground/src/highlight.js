// Line-based highlighter. Follows the same line classification as the parser, but never stops:
// anything it cannot place is marked invalid.

const escapeHtml = (s) => s.replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' })[c])
const span = (cls, s) => (s ? `<span class="tk-${cls}">${escapeHtml(s)}</span>` : '')
const tabs = (n) => '<span class="tk-tab">\t</span>'.repeat(n)

/** The inside of a quoted value: valid escapes, and anything that would be an error. */
function quotedBody(s) {
	let html = ''
	let last = 0
	for (const m of s.matchAll(/\\(?:[\\"nt]|u\{[0-9a-fA-F]{1,6}\})|\\.?|"/g)) {
		html += span('string', s.slice(last, m.index))
		html += span(m[0].length > 1 && /^\\(?:[\\"nt]|u\{)/.test(m[0]) ? 'escape' : 'invalid', m[0])
		last = m.index + m[0].length
	}
	return html + span('string', s.slice(last))
}

function valueList(s) {
	let html = ''
	let i = 0
	while (i < s.length) {
		const c = s[i]
		if (c === '[' || c === ']' || c === ',') {
			html += span('punct', c)
			i++
		} else if (c === '"') {
			let j = i + 1
			while (j < s.length && s[j] !== '"') j += s[j] === '\\' ? 2 : 1
			j = Math.min(j, s.length - 1)
			html += span('string', '"') + quotedBody(s.slice(i + 1, j)) + span('string', s.slice(j, j + 1))
			i = j + 1
		} else {
			let j = i
			while (j < s.length && !'[],"'.includes(s[j])) j++
			if (j === i) j++
			html += span('text', s.slice(i, j))
			i = j
		}
	}
	return html
}

function highlight(text, errorLine) {
	const lines = text.split('\n')
	const out = []
	let cur = null

	const hasValueLine = (i, depth) => {
		for (let j = i + 1; j < lines.length; j++) {
			const l = lines[j].replace(/[ \t]+$/, '')
			if (l === '') continue
			let d = 0
			while (l[d] === '\t') d++
			return d === depth && l[d] === ' '
		}
		return false
	}

	const value = (v, i, depth, width) => {
		cur = { depth, width, first: true, open: true, fence: false }
		if (hasValueLine(i, depth)) {
			if (v !== '"') return span('text', v)
			cur.fence = true
			return span('string', v)
		}
		if (v.length >= 2 && v.startsWith('"') && v.endsWith('"')) {
			return span('string', '"') + quotedBody(v.slice(1, -1)) + span('string', '"')
		}
		if (v.startsWith('[') && v.endsWith(']')) return valueList(v)
		return span(v === '"' ? 'invalid' : 'text', v)
	}

	for (let i = 0; i < lines.length; i++) {
		const raw = lines[i]
		const text = raw.replace(/[ \t]+$/, '')
		const trail = raw.slice(text.length)
		let html = ''

		if (text !== '') {
			let depth = 0
			while (text[depth] === '\t') depth++
			const rest = text.slice(depth)
			html = tabs(depth)

			if (cur && cur.first && cur.open && depth === cur.depth && rest[0] === ' ') {
				let spaces = 0
				while (rest[spaces] === ' ') spaces++
				const align = Math.min(spaces, cur.width)
				const body = rest.slice(align)
				html += span('align', ' '.repeat(align))
				if (spaces < cur.width) html += span('invalid', body)
				else if (!cur.fence) html += span('text', body)
				else html += body === '"' ? span('string', body) : quotedBody(body)
			} else if (rest[0] === '#') {
				html += span('comment', rest)
				if (cur) cur.open = false
			} else {
				cur = null
				const item = /^-( +)(.+)$/.exec(rest)
				const named = /^([a-z][a-z0-9-]*)([:!])(.*)$/.exec(rest)
				if (item) {
					html += span('dash', '-') + item[1] + value(item[2], i, depth, 2)
				} else if (named && named[2] === '!') {
					html += span('name', named[1]) + span('bang', '!') + span('invalid', named[3])
					cur = { depth, width: 0, first: false, open: false, fence: false }
				} else if (named && named[3] === '') {
					html += span('name', named[1]) + span('punct', ':')
					cur = { depth, width: 0, first: false, open: false, fence: false }
				} else if (named && named[3][0] === ' ') {
					const lead = /^ +/.exec(named[3])[0]
					html += span('name', named[1]) + span('punct', ':') + lead
					html += value(named[3].slice(lead.length), i, depth, named[1].length + 2)
				} else {
					html += span('invalid', rest)
				}
			}
		}

		html += escapeHtml(trail)
		out.push(errorLine === i + 1 ? `<span class="tk-errline">${html || ' '}</span>` : html)
	}
	// The final newline keeps the highlighted layer as tall as the textarea.
	return out.join('\n') + '\n'
}
