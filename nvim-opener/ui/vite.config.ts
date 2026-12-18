import { defineConfig } from 'vite';
import { viteSingleFile } from 'vite-plugin-singlefile';

const elmEsmPlugin = {
  name: 'elm-esm-global',
  transform(code: string, id: string) {
    if (id.endsWith('/src/elm.js')) {
      return code.replace(/\}\(this\)\);?\s*$/, '}(window));');
    }
    return null;
  },
};

export default defineConfig({
  plugins: [elmEsmPlugin, viteSingleFile()],
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    assetsInlineLimit: 100000000,
    cssCodeSplit: false,
  },
});
