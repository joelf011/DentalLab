// Configuração geral da app.

// Endereço da API (backend Fastify, pasta backend/ do repositório), já com o /api/v1.
// A API tem de estar a correr no PC (npm run dev). Conforme onde a app corre:
//   - Chrome ou simulador iOS no mesmo PC: http://localhost:3000/api/v1
//   - emulador Android: http://10.0.2.2:3000/api/v1 ("localhost" seria o próprio emulador)
//   - telemóvel real: http://<IP do PC>:3000/api/v1, com o telemóvel na mesma rede Wi-Fi
//     (o IP aparece no terminal da API, ao arrancar)
const urlApi = 'http://localhost:3000/api/v1';

// true  = a app usa os dados de demonstração (pastas dados/);
// false = a app faz os pedidos à API com o package http.
const usarDadosDemo = true;
