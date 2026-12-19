import assert from 'node:assert/strict';
import { test } from 'node:test';
import { outline, section, toMarkdown } from './rst.mjs';

const ctx = {
  commands: new Set(['ocx_project', 'ocx_probe']),
  variables: new Set(['OCX_PROBE']),
  urls: { command: '/b/commands/', variable: '/b/variables/' },
  lang: 'cmake',
  scope: 'ocx_probe',
};
const md = (rst, extra) => toMarkdown(rst, { ...ctx, ...extra });

// A page in the shape of CMake's own file.rst.
const FILE_RST = `Reading
^^^^^^^

.. parsed-literal::

  \`Reading\`_
    ocx_probe(\`FIND\`_ [REQUIRED])
    ocx_probe(\`UPDATE_COMMAND\`_ <out-var>)

.. signature:: ocx_probe(FIND [REQUIRED])
  :target: FIND
  :break: verbatim

  .. versionadded:: 0.4

  Locates the snapshot, see :variable:\`OCX_PROBE\`.

  .. versionchanged:: 0.5
    The search stops at :variable:\`CMAKE_SOURCE_DIR\`.

.. signature::
  ocx_probe(UPDATE_COMMAND <out-var>)

  Composes the command.

Details
~~~~~~~

\`\`--index\`\`
  Names the directory. See :command:\`ocx_project\` and :command:\`find_package\`.
\`\`--quiet\`\`
  Silences it; see :policy:\`CMP0135\`.

.. note::
  Careful.

.. warning::

  Really careful.
`;

test('file.rst constructs: headings, signature options, version notes, definition lists, roles, admonitions', () => {
  const out = md(FILE_RST);
  assert.match(out, /^### Reading \{#ocx_probe-reading\}$/m);
  assert.match(out, /^#### Details \{#ocx_probe-details\}$/m);
  assert.match(out, /^### FIND \{#ocx_probe-find\}\n\n```cmake\nocx_probe\(FIND \[REQUIRED\]\)\n```$/m);
  assert.match(out, /^\*\*New in version 0\.4\.\*\*$/m);
  assert.match(out, /^\*\*Changed in version 0\.5\.\*\* The search stops at \[`CMAKE_SOURCE_DIR`\]\(https:\/\/cmake\.org\/cmake\/help\/latest\/variable\/CMAKE_SOURCE_DIR\.html\)\.$/m);
  assert.match(out, /\[`OCX_PROBE`\]\(\/b\/variables\/#ocx_probe\)/);
  assert.match(out, /^\*\*`--index`\*\*\n\nNames the directory\. See \[`ocx_project`\]\(\/b\/commands\/#ocx_project\) and \[`find_package`\]\(https:\/\/cmake\.org\/cmake\/help\/latest\/command\/find_package\.html\)\.$/m);
  assert.match(out, /\[`CMP0135`\]\(https:\/\/cmake\.org\/cmake\/help\/latest\/policy\/CMP0135\.html\)/);
  assert.match(out, /^:::note\nCareful\.\n\n:::$/m);
  assert.match(out, /^:::caution\nReally careful\.\n\n:::$/m);
});

test('parsed-literal synopsis keeps its indentation and drops the link markup', () => {
  assert.match(md(FILE_RST), /```cmake\nReading\n {2}ocx_probe\(FIND \[REQUIRED\]\)\n {2}ocx_probe\(UPDATE_COMMAND <out-var>\)\n```/);
});

test('a reference resolves to a later signature target or section, in prose too', () => {
  const out = md('See `READ`_ and `Notes`_.\n\n.. signature:: ocx_probe(READ <f>)\n  :target: READ\n\n  Reads.\n\nNotes\n^^^^^\n\nx.');
  assert.match(out, /\[READ\]\(#ocx_probe-read\)/);
  assert.match(out, /\[Notes\]\(#ocx_probe-notes\)/);
});

test('depth moves the headings, scope prefixes the ids, a signature defaults to its operation', () => {
  const out = md('.. signature::\n  ocx_probe(UPDATE_COMMAND <v>)\n\nHeading\n^^^^^^^\n', { depth: 1, scope: '' });
  assert.match(out, /^## UPDATE_COMMAND \{#update_command\}$/m);
  assert.match(out, /^## Heading \{#heading\}$/m);
});

test('a signature named like its command adds no heading and keeps the command anchor', () => {
  const out = md('.. signature:: ocx_probe(x)\n  :target: ocx_probe\n\n  Text, see `ocx_probe`_.');
  assert.doesNotMatch(out, /^#/m);
  assert.match(out, /^```cmake\nocx_probe\(x\)\n```$/m);
  assert.match(out, /\[ocx_probe\]\(#ocx_probe\)/);
});

test('a shared target map lets one text reference a signature of another, and collect runs the first pass only', () => {
  const targets = new Map();
  assert.equal(md('.. signature:: ocx_probe(READ <f>)\n  :target: READ\n', { targets, collect: true }), '');
  assert.match(md('See `READ`_.', { targets, scope: '' }), /\[READ\]\(#ocx_probe-read\)/);
});

test('unknown constructs fail loudly', () => {
  assert.throws(() => md('.. frobnicate:: x\n\n   y'), /unknown directive \.\. frobnicate::/);
  assert.throws(() => md(':ref:`x`'), /unknown role :ref:/);
  assert.throws(() => md(':command:`ocx_nope`'), /no \.\. command:: block/);
  assert.throws(() => md(':variable:`OCX_NOPE`'), /no \.\. variable:: block/);
  assert.throws(() => md(':policy:`not-a-policy`'), /no \.\. policy:: block/);
  assert.throws(() => md('`Nowhere`_'), /names no signature target or section/);
  assert.throws(() => md('.. parsed-literal::\n\n  x(`GONE`_)'), /names no signature target/);
  assert.throws(() => md('.. signature:: ocx_probe(X)\n  :target: X\n  :break: all\n\n  t'), /only verbatim/);
  assert.throws(() => md('.. signature:: ocx_probe(X)\n  :colour: red\n\n  t'), /unknown \.\. signature:: option :colour:/);
  assert.throws(() => md('.. signature:: ocx_probe(lower)\n\n  t'), /without an operation or :target:/);
  assert.throws(() => md('.. versionadded:: soon\n'), /needs a version/);
  assert.throws(() => md('Title\n=====\n'), /unexpected heading/);
  assert.throws(() => md('Long title here\n^^^^\n'), /underline too short/);
});

test('outline and section: nested headings, entries left out, a level-2 section promoted to open a page', () => {
  const block = ['T', '---', '', 'One', '^^^', '', 'intro', '', '.. command:: c', '', '  Lead.', '', 'Sub', '"""', '', 'sub text', '', 'Two', '^^^', '', 'two text'].join('\n');
  const nodes = outline(block);
  assert.deepEqual(nodes.filter((n) => n.kind === 'heading').map((n) => [n.title, n.level]), [['T', 0], ['One', 1], ['Sub', 2], ['Two', 1]]);
  assert.deepEqual(section(nodes, 'One'), ['One', '^^^', '', 'intro', '', 'Sub', '"""', '', 'sub text']);
  assert.deepEqual(section(nodes, 'One', { own: true, heading: false }), ['intro']);
  assert.deepEqual(section(nodes, 'Sub'), ['Sub', '^^^', '', 'sub text']);
  assert.throws(() => section(nodes, 'Nope'), /no section "Nope"/);
  assert.match(toMarkdown(section(nodes, 'One').join('\n'), { ...ctx, scope: undefined, depth: 1 }), /^## One \{#one\}\n\nintro\n\n### Sub \{#sub\}/);
});
