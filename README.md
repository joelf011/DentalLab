# DentalLab

Sistema integrado de gestão para o **Laboratório Catarina Domingos - Laboratório de Prótese Dentária**.

Projeto desenvolvido no âmbito da unidade curricular **Projeto Integrado IV** da Licenciatura em Tecnologias e Design de Multimédia (ESTGV), ano letivo 2026/2027.

> **Em desenvolvimento.**

## Objetivo

Plataforma digital para centralizar a informação do laboratório e acompanhar todo o ciclo de vida dos trabalhos, desde o pedido feito pela clínica até à entrega.

## Componentes

| Componente | Descrição | Pasta |
| --- | --- | --- |
| Site e backoffice | Página do laboratório e portal do Administrador, do Colaborador e da Clínica | `frontend/web/` |
| Aplicação móvel | Encomendas da clínica e produção do laboratório | `app_mobile/` |
| API | Serviço de dados usado pelo site e pela app | `backend/` |
| Base de dados | Tabelas, vistas, funções, procedimentos, triggers e testes | `ModelosBaseDeDados/` |

## Como pôr a funcionar

1. **Base de dados:** [ModelosBaseDeDados/README.md](ModelosBaseDeDados/README.md).
2. **API:** [backend/README.md](backend/README.md). Com a API a correr, a documentação das rotas está em http://localhost:3000/api/v1/docs.
3. **Site:** dentro de `frontend/web`, `npm install` e `npm run dev`.
4. **App:** [app_mobile/README.md](app_mobile/README.md).

## Tecnologias

- **Site e backoffice:** React, TypeScript, Vite, Tailwind CSS
- **Aplicação móvel:** Flutter
- **API:** Node.js, Fastify, TypeScript
- **Base de dados:** PostgreSQL
