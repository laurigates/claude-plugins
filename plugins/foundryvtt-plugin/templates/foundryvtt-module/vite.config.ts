import { defineConfig, type Plugin } from 'vite';
import { viteStaticCopy } from 'vite-plugin-static-copy';

const MODULE_ID = '{{ module_id }}';

// Vite library build: a single ESM bundle at dist/<id>.mjs (the path
// module.json's `esmodules` references), plus static-copied manifest + assets.
// Foundry serves dist/ as the module root, so output paths must byte-match the
// manifest. The dev server proxies everything to Foundry on :30000 except this
// module's own files under /modules/<id>/, which Vite serves from source.
const BASE = `/modules/${MODULE_ID}/`;

// Foundry requests the built entry, dist/<id>.mjs. In dev that file does not
// exist, so answer with a stub that loads Vite's client (which reloads the page
// when a source file changes) and the TypeScript entry.
const serveEntry: Plugin = {
  name: 'serve-module-entry',
  apply: 'serve',
  configureServer(server) {
    server.middlewares.use((req, res, next) => {
      if (req.url?.split('?')[0] !== `${BASE}${MODULE_ID}.mjs`) return next();
      res.setHeader('Content-Type', 'text/javascript');
      res.end(`import '${BASE}@vite/client';\nimport '${BASE}src/module.ts';\n`);
    });
  },
};

export default defineConfig(({ mode }) => ({
  base: BASE,
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    sourcemap: mode === 'development',
    minify: false,
    target: 'es2022',
    lib: {
      entry: 'src/module.ts',
      formats: ['es'],
      fileName: () => `${MODULE_ID}.mjs`,
    },
  },
  plugins: [
    serveEntry,
    viteStaticCopy({
      targets: [
        { src: 'module.json', dest: '.' },
        { src: 'lang', dest: '.' },
        { src: 'styles', dest: '.' },
{%- if variant == "app" %}
        { src: 'templates', dest: '.' },
{%- endif %}
      ],
    }),
  ],
  server: {
    port: 30001,
    proxy: {
      [`^(?!${BASE})`]: 'http://localhost:30000/',
      '/socket.io': { target: 'ws://localhost:30000', ws: true },
    },
  },
}));
