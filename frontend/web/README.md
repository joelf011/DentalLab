# Site e backoffice DentalLab

Site do **Laboratório Catarina Domingos**, em **React + TypeScript + Vite** e **Tailwind CSS**. Tem três partes:

- **página pública:** apresentação do laboratório, contacto e páginas legais (privacidade, termos, cookies);
- **backoffice do laboratório:** Administrador e Colaborador (painel, encomendas, produção, clientes, colaboradores, catálogo, registo de atividades e configurações);
- **portal da clínica:** encomendas novas, acompanhamento, alertas e conta.

O site não fala com a base de dados: pede tudo à API (`backend/`).

## O que é preciso

- **Node.js 24** ou mais recente (`node --version`).
- A API a responder: a online (por omissão) ou a do PC (ver [backend/README.md](../../backend/README.md)).

## Arrancar no PC

Dentro da pasta `frontend/web`:

```bash
npm install     # só da primeira vez (e sempre que o package.json mudar)
npm run dev     # abre o site em http://localhost:5173
```

Por omissão, o site usa a **API online** (Render), com os dados reais do Supabase.
Para usar a API a correr no PC:

1. Copiar `.env.example` para `.env` (o `.env` não vai para o Git).
2. No `.env`, tirar o `#` da linha `DESTINO_API=http://localhost:3000`.
3. Voltar a arrancar o `npm run dev`.

### Como o site chega à API

O site pede sempre a `/api/v1/...`, no **próprio endereço** do site. Assim o cookie da sessão funciona sem configurações de CORS.

- **No PC:** o Vite passa esses pedidos à API (o `proxy` do `vite.config.ts`).
- **Online:** é o Vercel que os passa à API do Render (o `vercel.json`).

## Outros comandos

| Comando | O que faz |
| --- | --- |
| `npm run build` | Confirma os tipos (`tsc -b`) e gera o site final na pasta `dist/` |
| `npm run preview` | Abre a versão gerada em `dist/`, para a experimentar antes de publicar |
| `npm run lint` | Procura erros no código (ESLint). Tem de dar 0 erros |
| `npx prettier --check src` | Confirma a formatação. Para a corrigir: `npx prettier --write src` |

## Publicar

O site está publicado no **Vercel**: https://labcatarinadomingos.vercel.app.

Para o publicar noutro sítio:

1. `npm run build`.
2. Publicar o conteúdo da pasta `dist/` num alojamento de sites estáticos.
3. Fazer o mesmo que o `vercel.json`: passar os pedidos a `/api/...` para a API.
4. Juntar o endereço novo do site ao `CORS_ORIGENS` da API.

O site guarda a interface no navegador (service worker: `src/sw.js`, preparado no build pelo `vite.config.ts`). Quando há uma versão nova, aparece um aviso com o botão "Atualizar a aplicação".

## Organização

| Pasta / ficheiro | O que tem |
| --- | --- |
| `src/App.tsx` | Entrada, sessão, menu lateral e escolha do ecrã de cada perfil |
| `src/views/institucional/` | Página pública e páginas legais |
| `src/views/auth/` | Entrar e recuperar a palavra-passe |
| `src/views/backoffice/` | Ecrãs do laboratório e da clínica |
| `src/components/` | Peças reutilizadas: botões, avisos, odontograma, folha de impressão, ícones (SVG) |
| `src/api.ts` | Pedidos à API (`pedido`, `enviarFicheiro`) |
| `src/conversoes.ts` | Tipos das respostas da API e conversão para o formato dos ecrãs |
| `src/estados.ts`, `src/workflow.ts` | Estados das encomendas e regras de quem pode fazer o quê |
| `src/theme.tsx`, `src/index.css` | Modo claro e escuro |
| `public/` | Ícone do separador (`favicon.svg`) e ícones (`icons.svg`) |
| `scripts/` | `sincronizar-odontograma.mjs`: copia os desenhos dos dentes do site (`src/assets/odontograma.json`) para a app |
