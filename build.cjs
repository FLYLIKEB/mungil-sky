const fs = require('node:fs')
const code = require('esbuild').buildSync({
  entryPoints: ['main.js'],
  bundle: true,
  write: false,
  minify: true,
  legalComments: 'inline',
  nodePaths: (process.env.NODE_PATH || '').split(':').filter(Boolean),
}).outputFiles[0].text
const license = fs.readFileSync(require.resolve('three').replace(/build\/three.cjs$/, 'LICENSE'), 'utf8')
fs.writeFileSync(
  'Mungil.html',
  fs
    .readFileSync('shell.html', 'utf8')
    .replace(
      '<!--game-->',
      () => `<!--${license}--><script>${code.replaceAll('</script', '<\\/script')}</script>`,
    ),
)
