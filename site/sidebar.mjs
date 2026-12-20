// The sidebar of the site: six groups per docs/discovery/ia-plan.md. scripts/check-anchors.mjs asserts every page in site/pages
// is listed here and every entry has a page, so neither a page nor a link goes missing unnoticed.
export const GROUPS = [
  { label: 'Get started', items: [['Overview', '/'], ['Tutorial: run jq in a build', '/tutorial/']] },
  {
    label: 'Everyday',
    items: [
      ['Everyday guides', '/guides/'],
      ['Add or change a pinned tool', '/guides/add-a-tool/'],
      ['Run tools in a build step or as targets', '/guides/run-tools/'],
      ['Make find_package see a package', '/guides/find-package/'],
      ['Tell the module which ocx to use', '/guides/get-ocx/'],
      ['Update the vendored files', '/guides/update-vendored/'],
      ['Move from 0.4 to 0.5', '/guides/migrate-0-5/'],
    ],
  },
  {
    label: 'Integrate',
    items: [
      ['Download ocx, through a mirror if you need one', '/guides/download-ocx/'],
      ['Reproduce the build in CI', '/guides/ci/'],
      ['Build offline or frozen', '/guides/offline-and-frozen/'],
      ['Cross-build with the content of another platform', '/guides/cross-build/'],
      ['Provide tools and packages before project()', '/guides/toolchain-include/'],
      ['Use a compiler from a package', '/guides/compiler-from-a-package/'],
      ['Keep your own dependency provider', '/guides/chain-a-provider/'],
      ['Switch verification off on purpose', '/guides/policy/'],
    ],
  },
  {
    label: 'Concepts',
    items: [
      ['How find_ocx works', '/concepts/how-it-works/'],
      ['Three entry points', '/concepts/entry-points/'],
      ['When packages install', '/concepts/lazy-vs-eager/'],
      ['Exec form and target form', '/concepts/exec-form-and-targets/'],
      ['What is verified', '/concepts/trust/'],
      ['Environment and arguments', '/concepts/env-and-config/'],
    ],
  },
  {
    label: 'Troubleshooting',
    items: [['Configure errors', '/troubleshooting/configure-errors/'], ['Download errors', '/troubleshooting/download-errors/'], ['Removed names', '/troubleshooting/removed-names/'], ['Exit codes', '/troubleshooting/exit-codes/']],
  },
  {
    label: 'Reference',
    items: [['Commands', '/reference/commands/'], ['Variables', '/reference/variables/'], ['Findocx.cmake', '/reference/findocx/']],
  },
];
