import react from '@vitejs/plugin-react'
import { defineConfig, loadEnv } from 'vite'
import tailwindcss from '@tailwindcss/vite'

// https://vite.dev/config/
export default defineConfig(({ mode }) => {
  // Valores do ficheiro .env do site (se existir)
  const env = loadEnv(mode, process.cwd(), '')

  return {
    plugins: [react(), tailwindcss()],
    server: {
      // No PC (npm run dev), os pedidos a /api passam à API, como o Vercel faz online (vercel.json).
      // Assim o site e a API parecem o mesmo endereço, e o cookie da sessão funciona.
      // Por omissão, a API online (Render), com os dados reais do Supabase.
      // Para usar a API do próprio PC: no .env do site, DESTINO_API=http://localhost:3000
      proxy: {
        '/api': {
          target: env.DESTINO_API || 'https://dentallab-3ldt.onrender.com',
          changeOrigin: true,
        },
      },
    },
  }
})
