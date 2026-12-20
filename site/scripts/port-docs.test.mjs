import assert from 'node:assert/strict';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { buildPage, castScript, expander, frontMatter, load, snippetLines, toMdx, uncitedCasts } from './port-docs.mjs';
import { toMarkdown } from './rst.mjs';

const src = load();
const { expand, ctx } = expander(src);

/** An expander over a throwaway repo tree: { 'path': 'content' }. */
function fake(files) {
  const root = mkdtempSync(join(tmpdir(), 'port-'));
  for (const [p, t] of Object.entries(files)) {
    mkdirSync(dirname(join(root, p)), { recursive: true });
    writeFileSync(join(root, p), t);
  }
  return expander({ commands: [], variables: [], rd: (p) => readFileSync(join(root, p), 'utf8'), exists: (p) => existsSync(join(root, p)) });
}

const CAST = (doc) => `#!/usr/bin/env bash\n# cast: true\n# doc: ${doc}\n# title: First configure\n# region cast\ncmake -S . -B build\n# endregion cast\n`;

test('module blocks yield 9 commands and every variable with a name', () => {
  assert.deepEqual(
    src.commands.map((c) => c.name),
    ['ocx_bootstrap', 'ocx_project', 'ocx_package', 'ocx_policy', 'ocx_get_exec', 'ocx_toolchain', 'ocx_dependency_provider', 'ocx_provide_dependency', 'ocx_module_update'],
  );
  for (const v of ['OCX_BINARY_PIN', 'OCX_NO_CONSENT', 'OCX_NO_UPDATE_CHECK', 'OCX_SELF_UPDATE', 'OCX_NO_CONFIG_REFRESH', 'OCX_EXTRA_CA_CERTS']) assert.ok(src.variables.some((e) => e.name === v), v);
  assert.ok(src.variables.every((v) => v.lines.length), 'a variable entry has a description of its own');
});

test('reference pages convert; each command has a page of its own and the commands page lists them under the module sections', () => {
  const cmds = expand('<!-- cmake: commands -->', 't').text;
  for (const c of src.commands) {
    assert.match(cmds, new RegExp(`^- \\[\`${c.name}\`\\]\\(/integrations/cmake/reference/commands/${c.name}/\\): [A-Z]`, 'm'));
    assert.doesNotMatch(cmds, new RegExp(`^## ${c.name} `, 'm'));
  }
  assert.match(cmds, /^## Install the CLI \{#install-the-cli\}$/m);
  assert.match(cmds, /^## Tools and dependencies before `project\(\)` \{#tools-and-dependencies-before-project\}$/m);
  assert.throws(() => expand('<!-- cmake: command nope -->', 't'), /no command nope/);
  const vars = expand('<!-- cmake: variables -->', 't').text;
  for (const v of src.variables) assert.match(vars, new RegExp(`^## ${v.name} \\{#${v.name.toLowerCase()}\\}$`, 'm'));
  assert.doesNotMatch(expand('<!-- cmake: findocx -->', 't').text, /^Findocx$/m);
});

test('sections: a command page takes the sections it names; the entries of other pages stay out', () => {
  const run = expand('<!-- cmake: section The exec form -->', 't').text;
  assert.match(run, /^## The exec form \{#the-exec-form\}$/m);
  assert.match(run, /OCX_NO_CONSENT/); // the paragraph after the ocx_get_exec entry belongs to the section
  assert.doesNotMatch(run, /ocx_get_exec\(<out-var>/);
  assert.doesNotMatch(run, /^## ROOT/m);
  const own = expand('<!-- cmake: own Run the tools of a project or a package -->', 't').text;
  assert.match(own, /^## Run the tools of a project or a package \{#/m);
  assert.doesNotMatch(own, /The exec form/);
  assert.doesNotMatch(expand('<!-- cmake: intro Run the tools of a project or a package -->', 't').text, /^## /m);
  assert.throws(() => expand('<!-- cmake: section No such heading -->', 't'), /no section "No such heading"/);
  for (const c of src.commands) assert.match(expand(`<!-- cmake: command ${c.name} -->`, 't').text, /^```cmake\n\w+\(/m);
});

test('rst constructs', () => {
  assert.equal(toMarkdown('See :command:`ocx_project` and ``x``.', ctx), 'See [`ocx_project`](/integrations/cmake/reference/commands/ocx_project/) and `x`.');
  assert.match(toMarkdown('.. warning::\n\n   Careful.', ctx), /^:::caution\nCareful\.\n\n:::$/);
  assert.match(toMarkdown('Run::\n\n  cmake -P x\n', ctx), /^Run:\n\n```cmake\ncmake -P x\n```$/);
});

test('unknown directives, roles and targets fail loudly', () => {
  assert.throws(() => toMarkdown('.. frobnicate:: x\n\n   y', ctx), /unknown directive/);
  assert.throws(() => toMarkdown(':ref:`x`', ctx), /unknown role/);
  assert.throws(() => toMarkdown(':command:`ocx_nope`', ctx), /no \.\. command:: block/);
});

test('snippet: whole file, region with markers stripped and indent removed, language from extension', () => {
  const body = 'a = 1\n# region one\n  b = 2\n  # region inner\n  c = 3\n  # endregion\n# endregion one\nd = 4\n';
  assert.deepEqual(snippetLines(body, 'one'), ['b = 2', 'c = 3']);
  assert.deepEqual(snippetLines(body, ''), ['a = 1', '  b = 2', '  c = 3', 'd = 4']);
  const { expand: ex } = fake({ 'x/CMakeLists.txt': 'project(x)\n# region r\nfind_package(ocx)\n# endregion\n', 'y/ocx.toml': '[tools]\n' });
  assert.equal(ex('<!-- snippet: x/CMakeLists.txt#r -->', 'p').text, '```cmake title="CMakeLists.txt"\nfind_package(ocx)\n```');
  assert.equal(ex('<!-- snippet: y/ocx.toml title="ocx.toml in the project" -->', 'p').text, '```toml title="ocx.toml in the project"\n[tools]\n```');
});

test('snippet: a backtick run in the file widens the fence', () => {
  const { expand: ex } = fake({ 'd.md': '```sh\nx\n```\n' });
  assert.match(ex('<!-- snippet: d.md -->', 'p').text, /^````markdown/);
});

test('snippet: missing file, region or endregion fails with the page name', () => {
  const { expand: ex } = fake({ 'f.cmake': '# region r\nx\n', 'g.cmake': 'x\n' });
  assert.throws(() => ex('<!-- snippet: nope.cmake -->', 'guides/a.md'), /guides\/a\.md: snippet: nope\.cmake does not exist/);
  assert.throws(() => ex('<!-- snippet: g.cmake#r -->', 'p'), /no "region r" marker/);
  assert.throws(() => ex('<!-- snippet: f.cmake#r -->', 'p'), /no endregion/);
});

test('cast: emits a Terminal, flags the page as mdx, checks script, header and key', () => {
  const key = 'tutorial/first-configure';
  const { expand: ex } = fake({ [castScript(key)]: CAST(key), 'site/casts/bad__doc.sh': CAST('other'), 'site/casts/plain__x.sh': '# doc: plain/x\n' });
  const r = ex(`text\n<!-- cast: ${key} -->\n`, 'p');
  assert.match(r.text, /^<Terminal src="\/casts\/tutorial\/first-configure\.cast" title="First configure" \/>$/m);
  assert.deepEqual([r.mdx, r.casts], [true, [key]]);
  assert.equal(ex('no directive', 'p').mdx, false);
  assert.throws(() => ex('<!-- cast: no/script -->', 'p'), /no script site\/casts\/no__script\.sh/);
  assert.throws(() => ex('<!-- cast: bad/doc -->', 'p'), /declares "# doc: other"/);
  assert.throws(() => ex('<!-- cast: plain/x -->', 'p'), /lacks "# cast: true"/);
});

test('mdx page: declarations become JSX comments after the front matter, Terminal is imported, code fences stay', () => {
  const key = 'tutorial/first-configure';
  const { expand: ex } = fake({ [castScript(key)]: CAST(key) });
  const page = buildPage(ex, 'tutorial.md', `---\ntitle: T\ndescription: D\n---\n<!-- doc_type: tutorial -->\n<!-- doc_tier: first-steps -->\n\n## Step {#step}\n\n<!-- cast: ${key} -->\n\n\`\`\`html\n<!-- keep -->\n\`\`\`\n`);
  assert.equal(page.dest, 'tutorial.mdx');
  assert.match(page.text, /^---\ntitle: T\ndescription: D\neditUrl: .+\n---\n\{\/\* doc_type: tutorial \*\/\}\n\{\/\* doc_tier: first-steps \*\/\}\n\nimport Terminal from '@ocx-sh\/theme\/components\/Terminal\.astro';\n/);
  assert.match(page.text, /<!-- keep -->/);
  assert.doesNotMatch(page.text.replace(/```html[\s\S]*?```/, ''), /<!--/);
  assert.equal(toMdx('---\nt: 1\n---\nbody\n').includes('{/*'), false);
});

test('page without a cast stays .md; legacy header form still converts; retired port directive fails', () => {
  const { expand: ex } = fake({});
  const legacy = '<!-- doc_type: explanation -->\n<!-- description: Why. -->\n# Title\n\nBody [link](../guides/ci.md#x).\n';
  const page = buildPage(ex, 'concepts/a.md', legacy);
  assert.equal(page.dest, 'concepts/a.md');
  assert.match(page.text, /^---\ntitle: "Title"\ndescription: "Why\."\neditUrl: .+\n---\n<!-- doc_type: explanation -->\n/);
  assert.match(page.text, /\/integrations\/cmake\/guides\/ci\/#x/);
  assert.throws(() => buildPage(ex, 'a.md', '<!-- port: index.rst "X" -->\n# T\n'), /retired directive/);
  assert.throws(() => frontMatter('---\ntitle: T\n---\nx', 'a.md'), /needs description/);
});

test('the legacy --8<-- include is gone: a page using it fails the build', () => {
  const { expand: ex } = fake({});
  assert.throws(() => buildPage(ex, 'a.md', '---\ntitle: T\ndescription: D\n---\n--8<-- "x.cmake"\n'), /retired directive/);
});

test('front matter: a first heading equal to the title goes, after the declaration comments; another heading stays', () => {
  const page = (h1) => frontMatter(`---\ntitle: "Run jq"\ndescription: D\n---\n<!-- doc_type: tutorial -->\n\n# ${h1}\n\nBody\n`, 'a.md');
  assert.doesNotMatch(page('Run jq'), /^# /m);
  assert.match(page('Run jq'), /<!-- doc_type: tutorial -->\n\nBody/);
  assert.match(page('Another'), /^# Another$/m);
});

test('snippet: a cast fixture under site/casts/fixtures resolves like any repo file', () => {
  const out = expand('<!-- snippet: site/casts/fixtures/guides-add-a-tool__tool-typo/ocx.toml -->', 'p').text;
  assert.match(out, /^```toml title="ocx\.toml"\n\[tools\]/);
});

test('an uncited cast script is reported', () => {
  const built = [{ casts: ['a/b'] }];
  assert.deepEqual(uncitedCasts(built, [{ file: 'a__b.sh', doc: 'a/b' }, { file: 'c__d.sh', doc: 'c/d' }, { file: 'x.sh' }]), [{ file: 'c__d.sh', doc: 'c/d' }]);
});
