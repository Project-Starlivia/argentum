// Appended after the parser in the same module, so `parse` and `ArgentumError` are in scope.

const SAMPLE = [
	'# Aequo animo audi.',
	'titulus: Argentum me spectat',
	'auctoritas!',
	'notae: [argentum, argentum, fortasse argentum]',
	'',
	'factum: Cochlearia ex argento fiunt.',
	'        Meum non est argenteum,',
	'        sed cochlear ipsum errat.',
	'\tfons: somnium',
	'',
	'factum: Glans argentea non exstat.',
	'\tdeinde: Quid ergo erat illud heri?',
	'\tdeinde: "Noli eam \\"glandem\\" vocare"',
	'',
	'agenda:',
	'\t- A luna veniam petere',
	'\t- Lac emere',
	'',
].join('\n')

const src = document.getElementById('src')
const hl = document.getElementById('hl')
const out = document.getElementById('out')
const status = document.getElementById('status')
const viewTree = document.getElementById('view-tree')
const viewJson = document.getElementById('view-json')
let view = 'tree'

const el = (tag, cls, text) => {
	const e = document.createElement(tag)
	if (cls) e.className = cls
	if (text !== undefined) e.textContent = text
	return e
}

function renderNodes(nodes, isList) {
	const ul = el('ul')
	for (const node of nodes) {
		const li = el('li')
		const row = el('div', 'row mono')
		row.append(el('span', 'ln', String(node.line)))
		row.append(isList ? el('span', 'dash', '-') : el('span', 'name', node.name))
		if (node.value !== undefined) row.append(el('span', 'val', node.value === '' ? '​' : node.value))
		else if (!node.children && !node.list) row.append(el('span', 'none', 'empty'))
		else if (node.list && node.list.length === 0) row.append(el('span', 'none', 'empty list'))
		li.append(row)
		if (node.children) li.append(renderNodes(node.children, false))
		if (node.list && node.list.length) li.append(renderNodes(node.list, true))
		ul.append(li)
	}
	return ul
}

function count(root) {
	let n = 0
	const walk = (nodes) => {
		for (const node of nodes) {
			n++
			walk(node.children ?? node.list ?? [])
		}
	}
	walk(root.children ?? root.list ?? [])
	return n
}

function goToLine(line) {
	const lines = src.value.split('\n')
	const start = lines.slice(0, line - 1).reduce((sum, l) => sum + l.length + 1, 0)
	src.focus()
	src.setSelectionRange(start, start + (lines[line - 1] ?? '').length)
}

function update() {
	out.replaceChildren()
	let root
	try {
		root = parse(src.value)
		hl.innerHTML = highlight(src.value, 0)
	} catch (err) {
		if (!(err instanceof ArgentumError)) throw err
		hl.innerHTML = highlight(src.value, err.line)
		status.textContent = 'Error'
		status.className = 'bad'
		const box = el('button', 'error mono')
		box.type = 'button'
		box.append(el('b', '', `Line ${err.line}`), err.message.replace(/^line \d+: /, ''))
		box.title = 'Select the line'
		box.addEventListener('click', () => goToLine(err.line))
		out.append(box)
		return
	}
	const n = count(root)
	status.textContent = `OK · ${n} node${n === 1 ? '' : 's'}`
	status.className = ''
	if (view === 'json') {
		out.append(el('pre', '', JSON.stringify(root, null, 2)))
	} else if (n === 0) {
		out.append(el('div', 'empty-root mono', 'no nodes'))
	} else {
		const tree = renderNodes(root.children ?? root.list, Boolean(root.list))
		tree.className = 'tree'
		out.append(tree)
	}
}

function setView(next) {
	view = next
	viewTree.setAttribute('aria-pressed', String(next === 'tree'))
	viewJson.setAttribute('aria-pressed', String(next === 'json'))
	update()
}

// Tab inserts a tab; Enter keeps the indentation (tabs, and the spaces of a value line).
src.addEventListener('keydown', (e) => {
	if (e.key === 'Tab' && !e.ctrlKey && !e.metaKey && !e.altKey) {
		e.preventDefault()
		if (!e.shiftKey) document.execCommand('insertText', false, '\t')
	} else if (e.key === 'Enter' && !e.isComposing) {
		const before = src.value.slice(0, src.selectionStart)
		const lineText = before.slice(before.lastIndexOf('\n') + 1)
		const indent = /^\t*( +)?/.exec(lineText)[0]
		if (indent) {
			e.preventDefault()
			document.execCommand('insertText', false, '\n' + indent)
		}
	}
})
src.addEventListener('input', update)
src.addEventListener('scroll', () => {
	hl.scrollTop = src.scrollTop
	hl.scrollLeft = src.scrollLeft
})
viewTree.addEventListener('click', () => setView('tree'))
viewJson.addEventListener('click', () => setView('json'))
document.getElementById('reset').addEventListener('click', () => {
	src.value = SAMPLE
	update()
})

src.value = SAMPLE
update()
