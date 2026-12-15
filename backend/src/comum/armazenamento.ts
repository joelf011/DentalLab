import { existsSync, mkdirSync } from 'node:fs';
import { readFile, unlink, writeFile } from 'node:fs/promises';
import { basename, join } from 'node:path';
import { configuracao } from '../configuracao.ts';

// Onde ficam os ficheiros enviados (fotografias, STL...). Uma de duas:
// - no Supabase Storage, se houver SUPABASE_URL e SUPABASE_CHAVE_SECRETA. É o que se usa online:
//   no Render, o disco do servidor apaga-se sempre que a API reinicia, e os ficheiros perdiam-se;
// - senão, numa pasta deste PC (PASTA_FICHEIROS; por omissão, backend/ficheiros).
// A BD só guarda o nome com que cada ficheiro ficou guardado (coluna localizacao).

const { pasta, supabase } = configuracao.ficheiros;

const noSupabase = supabase.url !== '' && supabase.chave !== '';

// Endereço de um ficheiro no Storage: <projeto>/storage/v1/object/<bucket>/<nome>
function enderecoNoStorage(nome: string) {
  return `${supabase.url}/storage/v1/object/${supabase.bucket}/${encodeURIComponent(nome)}`;
}

// A chave secreta vai no cabeçalho "apikey" (as chaves novas do Supabase não vão no Authorization)
const cabecalhos = { apikey: supabase.chave };

// basename: mesmo que a BD tivesse um caminho, nunca se sai da pasta dos ficheiros
function caminhoNaPasta(nome: string) {
  return join(pasta, basename(nome));
}

// Guarda um ficheiro novo. Lança um erro se não conseguir.
export async function guardarFicheiro(nome: string, conteudo: Buffer, tipoConteudo: string) {
  if (!noSupabase) {
    mkdirSync(pasta, { recursive: true });
    await writeFile(caminhoNaPasta(nome), conteudo);
    return;
  }
  const resposta = await fetch(enderecoNoStorage(nome), {
    method: 'POST',
    headers: { ...cabecalhos, 'Content-Type': tipoConteudo },
    body: new Uint8Array(conteudo),
  });
  if (!resposta.ok) {
    throw new Error(`O Supabase Storage não guardou o ficheiro (${resposta.status}): ${await resposta.text()}`);
  }
}

// Devolve o conteúdo de um ficheiro, ou null se já não existir.
export async function lerFicheiro(nome: string): Promise<Buffer | null> {
  if (!noSupabase) {
    const caminho = caminhoNaPasta(nome);
    return existsSync(caminho) ? readFile(caminho) : null;
  }
  const resposta = await fetch(enderecoNoStorage(nome), { headers: cabecalhos });
  if (!resposta.ok) {
    const texto = await resposta.text();
    // Ficheiro que não existe: o Storage responde 400, com "statusCode":"404" na mensagem
    if (resposta.status === 404 || texto.includes('"statusCode":"404"')) {
      return null;
    }
    throw new Error(`O Supabase Storage não devolveu o ficheiro (${resposta.status}): ${texto}`);
  }
  return Buffer.from(await resposta.arrayBuffer());
}

// Apaga um ficheiro: quando o registo na BD falha depois de o ficheiro estar guardado,
// ou quando alguém o apaga (DELETE /ficheiros/:id).
// Se não conseguir, não lança erro: o que interessa é o erro que levou a apagar.
export async function apagarFicheiro(nome: string) {
  try {
    if (!noSupabase) {
      await unlink(caminhoNaPasta(nome));
      return;
    }
    await fetch(enderecoNoStorage(nome), { method: 'DELETE', headers: cabecalhos });
  } catch {
    // o ficheiro fica perdido no Storage (ou na pasta), mas sem registo na BD não aparece em lado nenhum
  }
}
