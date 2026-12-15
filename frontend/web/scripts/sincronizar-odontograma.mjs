import { readFileSync, writeFileSync } from 'node:fs'

const fonte = new URL('../src/assets/odontograma.json', import.meta.url)
const destino = new URL(
  '../../../app_mobile/lib/comum/widgets/formas_odontograma.g.dart',
  import.meta.url,
)
const { largura, altura, cores, dentes } = JSON.parse(
  readFileSync(fonte, 'utf8'),
)

// O Flutter desenha os mesmos contornos SVG com a API de Path, sem um pacote SVG.
const comandos = {
  M: ['moveTo', 2],
  Q: ['quadraticBezierTo', 4],
  C: ['cubicTo', 6],
  Z: ['close', 0],
}

function gerarPath(caminho, nome) {
  const codigo = ['    ' + nome + ': Path()']
  for (const [, comando, argumentos] of caminho.matchAll(/([A-Z])([^A-Z]*)/g)) {
    const [metodo, total] = comandos[comando] ?? []
    const pontos = argumentos.trim().split(/\s+/).filter(Boolean)
    if (
      !metodo ||
      pontos.length !== total ||
      pontos.some((p) => !Number.isFinite(Number(p)))
    ) {
      throw new Error('Comando SVG inválido: ' + comando + argumentos)
    }
    codigo.push('      ..' + metodo + '(' + pontos.join(', ') + ')')
  }
  codigo[codigo.length - 1] += ','
  return codigo
}

function gerarCor(nome, valor) {
  return 'const ' + nome + ' = Color(0xFF' + valor.slice(1) + ');'
}

const linhas = [
  '// Gerado por frontend/web/scripts/sincronizar-odontograma.mjs.',
  '// dart format off',
  "import 'dart:ui';",
  '',
  'const tamanhoDesenhoDente = Size(' + largura + ', ' + altura + ');',
  gerarCor('corRaizDente', cores.normal.raiz),
  gerarCor('corCoroaDente', cores.normal.coroa),
  gerarCor('corContornoDente', cores.normal.contorno),
  gerarCor('corDetalheDente', cores.normal.detalhe),
  gerarCor('corRaizDenteSelecionado', cores.selecionado.raiz),
  gerarCor('corCoroaDenteSelecionado', cores.selecionado.coroa),
  gerarCor('corContornoDenteSelecionado', cores.selecionado.contorno),
  gerarCor('corDetalheDenteSelecionado', cores.selecionado.detalhe),
  gerarCor('corMarcaDenteSelecionado', cores.marca),
  '',
  'typedef FormaDente = ({',
  '  Path contorno,',
  '  Path coroa,',
  '  Path detalheRaiz,',
  '  Path detalheCoroa,',
  '  Offset marca,',
  '});',
  '',
  'final formasOdontograma = <int, FormaDente>{',
]

for (const [numero, forma] of Object.entries(dentes)) {
  linhas.push(
    '  ' + numero + ': (',
    ...gerarPath(forma.contorno, 'contorno'),
    ...gerarPath(forma.coroa, 'coroa'),
    ...gerarPath(forma.detalheRaiz, 'detalheRaiz'),
    ...gerarPath(forma.detalheCoroa, 'detalheCoroa'),
    '    marca: const Offset(' + forma.marca.join(', ') + '),',
    '  ),',
  )
}
linhas.push('};', '')

const codigo = linhas.join('\n')
if (process.argv.includes('--check')) {
  if (readFileSync(destino, 'utf8').replace(/\r\n/g, '\n') !== codigo) {
    console.error(
      'Geometria do Flutter desatualizada. Execute este script sem --check.',
    )
    process.exitCode = 1
  }
} else {
  writeFileSync(destino, codigo)
}
