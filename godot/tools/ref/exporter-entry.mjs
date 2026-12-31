// Bundled by bake.cjs into the page: three's own GLTFExporter (r187, from the
// original's node_modules, read-only).
import { GLTFExporter } from 'three/examples/jsm/exporters/GLTFExporter.js'
window.__exportGLB = (root, opts) => new GLTFExporter().parseAsync(root, Object.assign({ binary: true, onlyVisible: true }, opts))
