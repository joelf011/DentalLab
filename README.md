# DentalLab

Sistema integrado de gestão para o **Laboratório Catarina Domingos - Laboratório de Prótese Dentária**.

Projeto desenvolvido no âmbito da unidade curricular **Projeto Integrado IV** da Licenciatura em Tecnologias e Design de Multimédia (ESTGV), ano letivo 2026/2027.

## Objetivo

Plataforma digital para centralizar a informação do laboratório e acompanhar todo o ciclo de vida dos trabalhos, desde o pedido feito pela clínica até à entrega.

## Componentes

| Componente | Descrição | Pasta |
| --- | --- | --- |
| Site e backoffice | Página do laboratório e portal do Administrador, do Colaborador e da Clínica | `frontend/web/` |
| Aplicação móvel | Encomendas da clínica e produção do laboratório | `app_mobile/` |
| API | Serviço de dados usado pelo site e pela app | `backend/` |
| Base de dados | Tabelas, vistas, funções, procedimentos, triggers e testes | `ModelosBaseDeDados/` |

## Online

| O quê | Onde |
| --- | --- |
| Site | https://labcatarinadomingos.vercel.app (Vercel) |
| API | https://dentallab-3ldt.onrender.com/api/v1 (Render). Documentação das rotas: `/api/v1/docs` |
| Base de dados | PostgreSQL no Supabase |
| App | APK para Android: ver [app_mobile/README.md](app_mobile/README.md) |

A API do Render adormece quando não é usada: o primeiro pedido pode demorar cerca de um minuto.

## Como pôr a funcionar num PC

É preciso ter instalado: **PostgreSQL** (com o pgAdmin), **Node.js 24** ou mais recente e, para a app, o **Flutter**.

1. **Base de dados.** No pgAdmin, criar a BD `abd_lab_cd` e correr `ModelosBaseDeDados/sql/script_completo.sql`.
   Para ter dados de demonstração (clínicas, colaboradores e encomendas em todos os estados), correr também `sql/07_dados_exemplo.sql`.
   Pormenores e contas: [ModelosBaseDeDados/README.md](ModelosBaseDeDados/README.md).
2. **API.** Em `backend/`, copiar `.env.example` para `.env` e preencher a ligação à BD. Depois, `npm install` e `npm run dev`.
   Deve abrir http://localhost:3000/api/v1/saude com `{"api":"ok","bd":"ok"}`.
   Pormenores: [backend/README.md](backend/README.md).
3. **Site.** Em `frontend/web/`, copiar `.env.example` para `.env` e tirar o `#` da linha `DESTINO_API=http://localhost:3000`.
   Depois, `npm install` e `npm run dev`, e abrir http://localhost:5173.
   Pormenores: [frontend/web/README.md](frontend/web/README.md).
4. **App.** Em `app_mobile/`, `flutter pub get` e `flutter run`. Por omissão usa a API online;
   para a API do PC: `flutter run -d chrome --dart-define=URL_API=http://localhost:3000/api/v1`.
   Pormenores (e como gerar o APK): [app_mobile/README.md](app_mobile/README.md).

Para entrar, a conta do administrador é `admin@dentallab.local`, com a palavra-passe `Admin#2026`.
As outras contas de exemplo estão no README da base de dados.

## Tecnologias

- **Site e backoffice:** React, TypeScript, Vite, Tailwind CSS
- **Aplicação móvel:** Flutter
- **API:** Node.js, Fastify, TypeScript
- **Base de dados:** PostgreSQL
