const fs = require('node:fs')
const code = require('esbuild').buildSync({
  entryPoints: ['main.js'],
  bundle: true,
  write: false,
  minify: true,
  legalComments: 'inline',
  nodePaths: (process.env.NODE_PATH || '').split(':').filter(Boolean),
}).outputFiles[0].text
const license = fs.readFileSync(require.resolve('three').replace(/build\/three.cjs$/, 'LICENSE'), 'utf8') +
  '\n' + fs.readFileSync('THIRD-PARTY-NOTICES.txt', 'utf8').replaceAll('--', '- -')
fs.mkdirSync('v2-captures', { recursive: true })
const output = process.env.MUNGIL_OUTPUT || 'Mungil-Tea.html'
const pending = 'v2-captures/.build-' + process.pid + '.tmp'
fs.writeFileSync(
  pending,
  fs
    .readFileSync('shell.html', 'utf8')
    .replace(
      '<!--game-->',
      () =>
        `<!--${license}--><script id="musicData" type="application/octet-stream">${fs.readFileSync(process.env.MUNGIL_MUSIC || 'Morning_Tea_and_Iron.mp3', 'base64')}</script><script type="application/json" id="voices">${fs.readFileSync('voices.json', 'utf8')}</script><script>${code.replaceAll('</script', '<\\/script')}</script>`,
    ),
)

fs.renameSync(pending, output)
