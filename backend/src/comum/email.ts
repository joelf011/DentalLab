import nodemailer from 'nodemailer';
import { configuracao } from '../configuracao.ts';

// Envio de emails (recuperação da palavra-passe e formulário de contacto do site). Uma de três formas:
// 1. Brevo (BREVO_CHAVE_API no .env): por HTTPS. É o que se usa online, porque o Render gratuito bloqueia o SMTP.
// 2. SMTP (SMTP_HOST no .env): ex. Gmail, com uma "palavra-passe de aplicação". Serve no PC.
// 3. Nenhum: nada é enviado, o email aparece no terminal da API (para testar sem conta de email).

export interface Email {
  para: string;
  assunto: string;
  texto: string;
  responderA?: string; // quando se carrega em "Responder", a resposta vai para aqui
}

const { brevoChave, smtp, remetente } = configuracao.email;

// A ligação ao servidor SMTP (null se não houver servidor no .env)
const transporte = smtp.host
  ? nodemailer.createTransport({
      host: smtp.host,
      port: smtp.port,
      // Porta 465: ligação cifrada desde o início. Porta 587: começa normal e passa a cifrada (STARTTLS).
      secure: smtp.port === 465,
      auth: smtp.utilizador ? { user: smtp.utilizador, pass: smtp.palavraPasse } : undefined,
    })
  : null;

// O Brevo quer o remetente separado: "DentalLab <a@b.com>" → { name: 'DentalLab', email: 'a@b.com' }
function separarRemetente(texto: string) {
  const partes = texto.match(/^(.*)<(.+)>$/);
  if (!partes) {
    return { name: 'DentalLab', email: texto.trim() };
  }
  return { name: partes[1].trim() || 'DentalLab', email: partes[2].trim() };
}

// Envia pela API do Brevo (https://developers.brevo.com/docs/send-a-transactional-email)
async function enviarPeloBrevo(email: Email) {
  const resposta = await fetch('https://api.brevo.com/v3/smtp/email', {
    method: 'POST',
    headers: { 'api-key': brevoChave, 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({
      sender: separarRemetente(remetente),
      to: [{ email: email.para }],
      subject: email.assunto,
      textContent: email.texto,
      replyTo: email.responderA ? { email: email.responderA } : undefined,
    }),
  });
  if (!resposta.ok) {
    throw new Error(`O Brevo não enviou o email (${resposta.status}): ${await resposta.text()}`);
  }
}

// Envia um email. Se o envio falhar, lança um erro (quem chama decide o que fazer).
export async function enviarEmail(email: Email) {
  if (brevoChave) {
    return enviarPeloBrevo(email);
  }
  if (transporte) {
    await transporte.sendMail({
      from: remetente,
      to: email.para,
      subject: email.assunto,
      text: email.texto,
      replyTo: email.responderA,
    });
    return;
  }
  console.log(
    `\n--- Email (não enviado: não há BREVO_CHAVE_API nem SMTP_HOST no .env) ---\n` +
      `Para: ${email.para}\nAssunto: ${email.assunto}\n` +
      (email.responderA ? `Responder a: ${email.responderA}\n` : '') +
      `\n${email.texto}\n----------------------------------------------------\n`,
  );
}
