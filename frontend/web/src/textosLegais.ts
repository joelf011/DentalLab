// Os textos das páginas legais do site: Privacidade (#/privacidade), Cookies (#/cookies)
// e Termos de utilização (#/termos). A página que os mostra é views/institucional/PaginaLegal.tsx.
// Os dados do laboratório vêm de GET /laboratorio (rota pública, editável nas Configurações).

export type PaginaLegalId = 'privacidade' | 'cookies' | 'termos'

export const PAGINAS_LEGAIS: { id: PaginaLegalId; titulo: string }[] = [
  { id: 'privacidade', titulo: 'Política de Privacidade' },
  { id: 'cookies', titulo: 'Cookies e armazenamento' },
  { id: 'termos', titulo: 'Termos de utilização' },
]

export const ULTIMA_ATUALIZACAO = '15 de dezembro de 2026'

// Os dados do laboratório (GET /laboratorio)
export interface DadosLaboratorio {
  nome: string
  nif?: string | null
  morada?: string | null
  telefone?: string | null
  email?: string | null
}

// Uma secção: um título e blocos. Um bloco é um parágrafo (texto) ou uma lista (vários textos).
export interface SeccaoLegal {
  titulo: string
  blocos: (string | string[])[]
}

// Como contactar o laboratório, com os dados que houver
function contactos(lab: DadosLaboratorio) {
  const partes = [
    lab.email && `pelo e-mail ${lab.email}`,
    lab.telefone && `pelo telefone ${lab.telefone}`,
    lab.morada && `por carta para ${lab.morada}`,
  ].filter(Boolean)
  return partes.length
    ? partes.join(', ')
    : 'pelo formulário de contacto da página inicial'
}

function identificacao(lab: DadosLaboratorio) {
  return [lab.nome, lab.nif && `NIF ${lab.nif}`, lab.morada]
    .filter(Boolean)
    .join(', ')
}

export function textosLegais(
  pagina: PaginaLegalId,
  lab: DadosLaboratorio,
): SeccaoLegal[] {
  if (pagina === 'privacidade')
    return [
      {
        titulo: 'Quem é responsável pelos seus dados',
        blocos: [
          `O responsável pelo tratamento dos dados é o ${identificacao(lab)}.`,
          `Para qualquer questão sobre os seus dados, contacte-nos ${contactos(lab)}.`,
        ],
      },
      {
        titulo: 'Que dados tratamos',
        blocos: [
          [
            'Contas de acesso ao portal: nome, e-mail, cargo e palavra-passe (guardada cifrada, nunca em texto).',
            'Clínicas e consultórios: nome, NIF, morada de faturação, e-mail e telefone.',
            'Encomendas: médico responsável, identificação do paciente, sexo, idade, data da próxima consulta, observações, dentes, cor, ficheiros (modelos 3D, fotografias e documentos) e notas trocadas com o laboratório.',
            'Registo de atividades: quem fez cada alteração no portal e quando, por segurança.',
            'Formulário de contacto da página inicial: nome, e-mail, assunto e mensagem. Estes dados são enviados por e-mail ao laboratório e não ficam guardados no site.',
          ],
        ],
      },
      {
        titulo: 'Para que usamos os dados',
        blocos: [
          [
            'Receber, produzir e entregar as encomendas das clínicas (execução do contrato).',
            'Gerir as contas e a segurança do portal, incluindo o registo de atividades (interesse legítimo e cumprimento de obrigações legais).',
            'Responder aos pedidos feitos pelo formulário de contacto (diligências a pedido do interessado).',
          ],
          'Os dados dos pacientes são enviados pela clínica, que é responsável por ter fundamento para os partilhar com o laboratório. O laboratório usa-os apenas para fazer o trabalho pedido.',
          'Não usamos os dados para publicidade nem os vendemos a terceiros.',
        ],
      },
      {
        titulo: 'Quem trata os dados por nossa conta',
        blocos: [
          'Para o portal funcionar, usamos serviços de terceiros, que tratam os dados apenas segundo as nossas instruções:',
          [
            'Supabase: base de dados e armazenamento dos ficheiros.',
            'Render: servidor da aplicação.',
            'Vercel: alojamento do site.',
            'Brevo: envio dos e-mails do portal (por exemplo, recuperar a palavra-passe).',
          ],
          'Alguns destes serviços podem guardar dados fora de Portugal. Nesse caso, a transferência faz-se com as garantias previstas no Regulamento Geral sobre a Proteção de Dados (RGPD).',
        ],
      },
      {
        titulo: 'Durante quanto tempo',
        blocos: [
          [
            'Contas: enquanto estiverem ativas. Uma conta desativada deixa de ter acesso, mas o histórico das encomendas mantém-se.',
            'Encomendas, ficheiros e notas: durante o tempo necessário ao trabalho e pelos prazos exigidos por lei (por exemplo, a documentação dos dispositivos médicos feitos por medida e a documentação fiscal).',
            'Mensagens do formulário de contacto: não ficam guardadas no site.',
          ],
        ],
      },
      {
        titulo: 'Os seus direitos',
        blocos: [
          'Pode pedir o acesso aos seus dados, a sua correção, o seu apagamento, a limitação ou a oposição ao tratamento e a portabilidade, nos termos do RGPD.',
          'Os dados da clínica podem ser corrigidos no próprio portal (na página Conta, em "Pedir alteração dos dados"). Para os restantes pedidos, contacte-nos ' +
            contactos(lab) +
            '.',
          'Tem também o direito de apresentar reclamação à Comissão Nacional de Proteção de Dados (CNPD), em www.cnpd.pt.',
        ],
      },
      {
        titulo: 'Segurança',
        blocos: [
          'As ligações ao portal são cifradas (HTTPS), as palavras-passe são guardadas cifradas, cada perfil (laboratório ou clínica) só vê o que lhe diz respeito e as alterações ficam registadas.',
        ],
      },
      {
        titulo: 'Alterações a esta política',
        blocos: [
          'Esta política pode ser atualizada. A data da última atualização está no topo da página.',
        ],
      },
    ]

  if (pagina === 'cookies')
    return [
      {
        titulo: 'O que usamos',
        blocos: [
          'Este site não usa cookies de publicidade nem de análise. Usa apenas o que é estritamente necessário para funcionar, por isso não pede consentimento:',
          [
            'Cookie "sessao": mantém a sessão iniciada no portal. Só o servidor o lê (HttpOnly), só é enviado ao próprio site (SameSite=Strict) e dura até terminar a sessão ou, no máximo, 7 dias.',
            'Preferência "lcd-theme" (armazenamento local do navegador): lembra se escolheu o modo claro ou escuro.',
            'Cópia local "dentallab" (IndexedDB): guarda as últimas listas que consultou no portal, para continuar a vê-las sem ligação. É apagada quando termina a sessão.',
            'Cache do site (service worker): guarda os ficheiros do site e a lista pública de serviços, para o site abrir mais depressa e sem ligação.',
          ],
        ],
      },
      {
        titulo: 'Como apagar',
        blocos: [
          'Pode apagar estes dados nas definições do seu navegador (cookies e dados de sites). Ao terminar a sessão no portal, a sessão e a cópia local são apagadas.',
          'Se apagar o cookie "sessao", terá de iniciar sessão outra vez.',
        ],
      },
      {
        titulo: 'Mais informação',
        blocos: [
          'Sobre o tratamento dos seus dados, consulte a Política de Privacidade.',
        ],
      },
    ]

  return [
    {
      titulo: 'O portal',
      blocos: [
        `O portal do ${lab.nome} serve para as clínicas e consultórios enviarem encomendas de próteses dentárias e acompanharem o seu andamento, e para a equipa do laboratório gerir a produção.`,
        'Ao usar o portal, aceita estes termos.',
      ],
    },
    {
      titulo: 'Contas',
      blocos: [
        [
          'O registo de uma clínica fica à espera de aprovação do laboratório.',
          'A conta é pessoal: não partilhe a palavra-passe. É responsável pelo que for feito com a sua conta.',
          'O laboratório pode suspender uma conta em caso de uso indevido.',
        ],
      ],
    },
    {
      titulo: 'Encomendas e ficheiros',
      blocos: [
        [
          'Os dados da encomenda devem estar corretos e completos. O prazo de entrega é definido pelo laboratório quando aceita a encomenda.',
          'A clínica é responsável pelos dados dos pacientes que envia e por ter fundamento para os partilhar com o laboratório.',
          'Só são aceites ficheiros dos formatos indicados, com até 50 MB cada. Não envie conteúdos ilegais ou que não tenha o direito de partilhar.',
        ],
      ],
    },
    {
      titulo: 'Disponibilidade',
      blocos: [
        'O laboratório procura manter o portal sempre disponível, mas podem existir interrupções (por exemplo, manutenção ou falhas de ligação). Nesses casos, contacte o laboratório ' +
          contactos(lab) +
          '.',
      ],
    },
    {
      titulo: 'Conteúdos',
      blocos: [
        'Os textos, imagens e logótipos do site pertencem ao laboratório e não podem ser usados sem autorização.',
      ],
    },
    {
      titulo: 'Reclamações e lei aplicável',
      blocos: [
        'Pode apresentar reclamação no Livro de Reclamações Eletrónico (www.livroreclamacoes.pt). Estes termos regem-se pela lei portuguesa.',
        'Estes termos podem ser atualizados. A data da última atualização está no topo da página.',
      ],
    },
  ]
}
