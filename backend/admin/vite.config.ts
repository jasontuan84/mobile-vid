import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

// Served by the service at /admin; in development the API is proxied.
export default defineConfig({
  base: '/admin/',
  plugins: [react()],
  server: {
    port: 5173,
    proxy: { '/api': 'http://localhost:8080' },
  },
});
