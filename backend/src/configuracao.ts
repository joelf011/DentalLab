// Lê o ficheiro .env e coloca os valores em process.env.
// (é uma função do próprio Node.js, não precisa de nenhum pacote)
// Online, no Render, não há .env: os valores são postos no painel do Render (Environment)
// e já chegam em process.env. Por isso, se não houver .env, a API continua.
try {
  process.loadEnvFile();
} catch {
  console.log('Sem ficheiro .env: as definições vêm das variáveis de ambiente.');
}

// Sem segredo, ou com um segredo curto, seria fácil criar tokens de login falsos.
// Por isso a API não arranca sem um segredo de pelo menos 32 caracteres.
if (!process.env.JWT_SEGREDO || process.env.JWT_SEGREDO.length < 32) {
  console.error(
    'Falta o JWT_SEGREDO, com pelo menos 32 caracteres. No PC: copia o .env.example para .env e preenche-o ' +
      '(lá diz como gerar o segredo). No Render: põe-no em Environment.',
  );
  process.exit(1);
}

// Todas as definições da aplicação ficam aqui, num só sítio.
export const configuracao = {
  porta: Number(process.env.PORT ?? 3000),
  // Sites React que podem usar a API. No .env estão separados por vírgulas;
  // aqui ficam numa lista: ['http://localhost:5173', 'http://localhost:5174']
  corsOrigens: (process.env.CORS_ORIGENS ?? '')
    .split(',')
    .map((origem) => origem.trim())
    .filter((origem) => origem !== ''),
  bd: {
    // A BD indica-se de uma de duas formas:
    // - DB_URL: o endereço completo, como o Supabase o mostra (postgresql://utilizador:palavra-passe@servidor:porta/bd);
    // - ou DB_HOST, DB_PORT, DB_NAME, DB_USER e DB_PASSWORD, cada um na sua linha (como no pgAdmin).
    // Com DB_URL, os outros cinco são ignorados.
    connectionString: process.env.DB_URL || undefined,
    host: process.env.DB_HOST,
    port: Number(process.env.DB_PORT ?? 5432),
    database: process.env.DB_NAME,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    // Ligação cifrada (SSL): obrigatória numa BD na internet, como a do Supabase (DB_SSL=true).
    // Cifra a ligação, mas não confirma o certificado do servidor (o Supabase usa um certificado próprio).
    ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: false } : undefined,
  },
  jwt: {
    // Segredo para assinar os tokens de login. Está no .env e nunca vai para o Git.
    segredo: process.env.JWT_SEGREDO,
    // Durante quanto tempo um login é válido: 7 dias, em segundos. Depois disso, é preciso entrar outra vez.
    // O token da app e o cookie do site duram o mesmo.
    validade: 7 * 24 * 60 * 60,
    // Segredo dos links de recuperação da palavra-passe. É diferente do do login (acrescenta-se um texto ao fim),
    // para que um link de recuperação nunca sirva como sessão, nem o contrário.
    segredoRecuperacao: `${process.env.JWT_SEGREDO}:recuperacao`,
    // Durante quanto tempo um link de recuperação serve: 1 hora, em segundos.
    validadeRecuperacao: 60 * 60,
  },
  email: {
    // Chave da API do Brevo (serviço de email gratuito). Com ela, os emails vão pelo Brevo, por HTTPS:
    // é o que se usa online, porque o Render gratuito bloqueia o SMTP. Ver comum/email.ts.
    brevoChave: process.env.BREVO_CHAVE_API ?? '',
    // Servidor de email (SMTP), usado se não houver chave do Brevo.
    // Sem nenhum dos dois, os emails não são enviados: aparecem no terminal da API.
    smtp: {
      host: process.env.SMTP_HOST ?? '',
      port: Number(process.env.SMTP_PORT ?? 587),
      utilizador: process.env.SMTP_UTILIZADOR ?? '',
      palavraPasse: process.env.SMTP_PALAVRA_PASSE ?? '',
    },
    // Quem aparece como remetente dos emails da API ("Nome <email>").
    // Com o Brevo, o email tem de ser um remetente confirmado na conta do Brevo (Senders).
    remetente: process.env.EMAIL_REMETENTE ?? 'DentalLab <nao-responder@dentallab.local>',
    // Para onde vão as mensagens do formulário de contacto do site
    laboratorio: process.env.EMAIL_LABORATORIO ?? 'geral@dentallab.local',
  },
  ficheiros: {
    // Os ficheiros enviados (fotografias, STL...) ficam no Supabase Storage, se houver os dois valores abaixo
    // (é o que se usa online). Sem eles, ficam numa pasta do PC. Ver comum/armazenamento.ts.
    supabase: {
      // Endereço do projeto: https://<id do projeto>.supabase.co
      url: process.env.SUPABASE_URL ?? '',
      // Chave secreta do projeto (sb_secret_...): dá acesso a tudo, por isso só fica no .env ou no Render
      chave: process.env.SUPABASE_CHAVE_SECRETA ?? '',
      // O "bucket" (pasta) do Storage onde ficam, criado à mão no Supabase, privado
      bucket: 'ficheiros',
    },
    // Pasta do PC, quando não se usa o Supabase. Por omissão, backend/ficheiros (fora do Git).
    pasta: process.env.PASTA_FICHEIROS || 'ficheiros',
    // Tamanho máximo de cada ficheiro: 50 MB (os ficheiros STL dos scanners podem ser grandes)
    tamanhoMaximo: 50 * 1024 * 1024,
  },
  // Endereço do site, para os links que vão nos emails (ex.: recuperar a palavra-passe)
  urlSite: process.env.URL_SITE ?? 'http://localhost:5173',
  bcrypt: {
    // O "custo" do bcrypt ao calcular o hash de uma palavra-passe: quanto maior, mais lento é calcular cada hash
    // e, por isso, adivinhar a palavra-passe a partir dele. É o mesmo dos hashes que já estão na BD.
    custo: 12,
  },
};
