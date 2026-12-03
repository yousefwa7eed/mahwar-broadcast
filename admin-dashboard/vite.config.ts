import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// base './' so the same build works from file:// inside Electron and from a web host.
export default defineConfig({
  base: './',
  plugins: [react()],
  build: {
    outDir: 'dist',
    target: 'chrome120',
    sourcemap: false,
    chunkSizeWarningLimit: 900,
  },
  server: { port: 5173, strictPort: true },
});
