import react from '@vitejs/plugin-react'
import { defineConfig, loadEnv } from 'vite'
import tailwindcss from '@tailwindcss/vite'

// O navegador usa /api no próprio site para conservar o cookie da sessão.
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), '')
  return {
    plugins: [react(), tailwindcss()],
    server: {
      proxy: {
        '/api': {
          target:
            env.DESTINO_API ||
            process.env.DESTINO_API ||
            'https://dentallab-3ldt.onrender.com',
          changeOrigin: true,
        },
      },
    },
  }
})
