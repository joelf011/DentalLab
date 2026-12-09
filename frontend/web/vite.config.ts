import react from '@vitejs/plugin-react'
import { defineConfig, loadEnv, type Plugin } from 'vite'
import tailwindcss from '@tailwindcss/vite'
import { createHash } from 'node:crypto'
import { readdirSync, readFileSync } from 'node:fs'

// Service worker do site (src/sw.js). No build, troca no sw.js:
//   - __FICHEIROS__ pela lista dos ficheiros da interface desta versão: os do build
//     (os nomes mudam em cada versão, ex.: /assets/index-DfJEtbl5.js) e os da pasta public;
//   - __VERSAO__ por um resumo dessa lista e do próprio sw.js: muda sempre que o site muda,
//     e é assim que o navegador sabe que há uma versão nova.
// E grava o resultado em dist/sw.js.
function serviceWorker(): Plugin {
  return {
    name: 'service-worker',
    apply: 'build',
    enforce: 'post', // depois dos outros plugins, para o index.html já estar na lista
    generateBundle(_opcoes, bundle) {
      const doBuild = Object.keys(bundle).map((nome) => `/${nome}`)
      const daPastaPublic = readdirSync('public').map((nome) => `/${nome}`)
      const ficheiros = ['/', ...doBuild, ...daPastaPublic].sort()
      const modelo = readFileSync('src/sw.js', 'utf8')
      const versao = createHash('sha256')
        .update(ficheiros.join(',') + modelo)
        .digest('hex')
        .slice(0, 10)
      const codigo = modelo
        .replace("'__VERSAO__'", `'${versao}'`)
        .replace('= __FICHEIROS__', `= ${JSON.stringify(ficheiros, null, 2)}`)
      this.emitFile({ type: 'asset', fileName: 'sw.js', source: codigo })
    },
  }
}

// https://vite.dev/config/
export default defineConfig(({ mode }) => {
  // Valores do ficheiro .env do site (se existir)
  const env = loadEnv(mode, process.cwd(), '')

  return {
    plugins: [react(), tailwindcss(), serviceWorker()],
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
