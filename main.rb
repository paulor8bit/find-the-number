#!/usr/bin/env ruby
# frozen_string_literal: true

# ╔══════════════════════════════════════════════════════════════╗
#   Jogo de Adivinhação — descubra o número secreto!
#   Ruby puro, sem gems. Execute com: ruby main.rb
# ╚══════════════════════════════════════════════════════════════╝

require "json"
require "time"

# ───────────────────────────── Cores e estilo ─────────────────────────────
module Estilo
  ATIVO = $stdout.tty? && ENV["NO_COLOR"].nil?

  CODIGOS = { bold: 1, dim: 2, italic: 3, underline: 4, gray: 90 }.freeze

  PALETA = {
    rosa: [255, 105, 180], roxo: [167, 139, 250], azul: [96, 165, 250],
    ciano: [34, 211, 238], verde: [74, 222, 128], amarelo: [250, 204, 21],
    laranja: [251, 146, 60], vermelho: [248, 113, 113], gelo: [147, 197, 253],
    branco: [241, 245, 249], cinza: [100, 116, 139]
  }.freeze

  module_function

  def s(texto, *estilos)
    return texto.to_s unless ATIVO && !estilos.empty?

    codigos = estilos.map do |e|
      if e.is_a?(Array) then "38;2;#{e.join(';')}"
      elsif PALETA.key?(e) then "38;2;#{PALETA[e].join(';')}"
      else CODIGOS.fetch(e)
      end
    end
    "\e[#{codigos.join(';')}m#{texto}\e[0m"
  end

  # Pinta cada caractere interpolando entre duas cores.
  def gradiente(texto, de, ate)
    return texto unless ATIVO

    chars = texto.chars
    n = [chars.size - 1, 1].max
    chars.each_with_index.map do |ch, i|
      next ch if ch == " "

      t = i / n.to_f
      cor = de.zip(ate).map { |a, b| (a + (b - a) * t).round }
      s(ch, cor, :bold)
    end.join
  end

  def limpar_tela
    print(ATIVO ? "\e[2J\e[H" : "\n" * 3)
  end

  def cursor(visivel)
    print(visivel ? "\e[?25h" : "\e[?25l") if ATIVO
  end

  def pausa(segundos)
    sleep(segundos) if ATIVO
  end

  def digitar(texto, atraso = 0.012)
    texto.each_char do |c|
      print c
      $stdout.flush
      pausa(atraso)
    end
    puts
  end
end

include Estilo

# ───────────────────────────── Configuração ─────────────────────────────
Dificuldade = Struct.new(:nome, :maximo, :tentativas, :multiplicador, :dicas, :cor)

DIFICULDADES = [
  Dificuldade.new("Fácil",   10,   4, 1, 1, :verde),
  Dificuldade.new("Normal",  50,   6, 2, 2, :ciano),
  Dificuldade.new("Médio",   100,  7, 3, 2, :amarelo),
  Dificuldade.new("Difícil", 500,  9, 5, 3, :laranja),
  Dificuldade.new("Insano",  1000, 10, 8, 3, :vermelho)
].freeze

ARQUIVO_RECORDES = File.join(__dir__, "recordes.json")

LOGO = [
  "╔═╗╔╦╗╦╦  ╦╦╔╗╔╦ ╦╔═╗",
  "╠═╣ ║║║╚╗╔╝║║║║╠═╣║╣ ",
  "╩ ╩═╩╝╩ ╚╝ ╩╝╚╝╩ ╩╚═╝"
].freeze

# ───────────────────────────── Utilidades de UI ─────────────────────────────
def logo
  puts
  LOGO.each { |linha| puts "     " + gradiente(linha, PALETA[:rosa], PALETA[:ciano]) }
  puts "     " + s("✦ o jogo do número secreto ✦", :roxo, :italic)
  puts
end

def linha(largura = 52)
  puts "  " + s("─" * largura, :cinza)
end

def titulo(texto)
  puts
  puts "  " + s("▍", :rosa) + s(texto, :bold, :branco)
  puts
end

def ler(rotulo = nil)
  print "  "
  print s(rotulo, :gray) + " " if rotulo
  print s("❯ ", :rosa, :bold)
  $stdout.flush
  entrada = $stdin.gets
  raise Interrupt if entrada.nil?

  entrada.strip
end

def aguardar_enter(texto = "Pressione Enter para continuar")
  ler(texto)
end

def opcao(tecla, texto, detalhe = nil)
  extra = detalhe ? "  " + s(detalhe, :gray) : ""
  puts "   " + s("[#{tecla}]", :roxo, :bold) + " " + texto + extra
end

# ───────────────────────────── Recordes ─────────────────────────────
module Recordes
  module_function

  def todos
    return [] unless File.exist?(ARQUIVO_RECORDES)

    JSON.parse(File.read(ARQUIVO_RECORDES))
  rescue JSON::ParserError, SystemCallError
    []
  end

  # Salva e devolve a posição (1..10) no ranking, ou nil se não entrou.
  def registrar(registro)
    lista = (todos << registro).sort_by { |r| -r["pontos"] }.first(10)
    File.write(ARQUIVO_RECORDES, JSON.pretty_generate(lista))
    idx = lista.index { |r| r.equal?(registro) }
    idx && idx + 1
  rescue SystemCallError
    nil
  end

  def melhor
    todos.first
  end
end

# ───────────────────────────── A partida ─────────────────────────────
class Partida
  LARGURA_BARRA = 40

  attr_reader :pontos, :tentativas_usadas

  def initialize(jogador, dificuldade, sequencia)
    @jogador = jogador
    @dif = dificuldade
    @sequencia = sequencia
    @secreto = rand(1..dificuldade.maximo)
    @min = 1
    @max = dificuldade.maximo
    @chutes = []
    @dicas = []
    @mensagem = nil
    @estado = :jogando
    @pontos = 0
  end

  def venceu? = @estado == :venceu
  def tentativas_usadas = @chutes.size
  def restantes = @dif.tentativas - @chutes.size

  def jogar
    while @estado == :jogando
      desenhar
      processar(ler("Seu chute #{s("(#{@min}–#{@max})", :gray)} · #{s('d', :roxo)}#{s('=dica', :gray)} #{s('s', :roxo)}#{s('=desistir', :gray)}"))
    end
    @pontos = calcular_pontos if venceu?
    desenhar
    venceu? ? celebrar : lamentar
    self
  end

  private

  # ── Entrada ──
  def processar(entrada)
    case entrada.downcase
    when "d", "dica" then usar_dica
    when "s", "sair", "desistir" then @estado = :desistiu
    when /\A\d+\z/ then chutar(entrada.to_i)
    when "" then @mensagem = aviso("Digite um número para chutar.")
    else @mensagem = aviso("\"#{entrada}\" não é um número válido.")
    end
  end

  def chutar(valor)
    if valor < 1 || valor > @dif.maximo
      return @mensagem = aviso("O número está entre 1 e #{@dif.maximo}.")
    end
    if @chutes.any? { |c| c[:valor] == valor }
      return @mensagem = aviso("Você já chutou #{valor}! Essa não conta. 😉")
    end

    distancia = (valor - @secreto).abs
    anterior = @chutes.last
    @chutes << { valor: valor, distancia: distancia }

    if distancia.zero?
      @estado = :venceu
      @mensagem = nil
      return
    end

    if valor < @secreto
      @min = [@min, valor + 1].max
      direcao = s("↑ é MAIOR", :bold, :branco)
    else
      @max = [@max, valor - 1].min
      direcao = s("↓ é MENOR", :bold, :branco)
    end

    tendencia =
      if anterior.nil? then ""
      elsif distancia < anterior[:distancia] then "  " + s("esquentando ↗", :laranja, :italic)
      elsif distancia > anterior[:distancia] then "  " + s("esfriando ↘", :gelo, :italic)
      else "  " + s("mesma distância", :gray, :italic)
      end

    nome, cor = temperatura(distancia)
    @mensagem = "#{s(valor, :bold, cor)}  #{direcao}  #{s(nome, cor, :bold)}#{tendencia}"
    @estado = :perdeu if restantes.zero?
  end

  def usar_dica
    if @dicas.size >= @dif.dicas
      return @mensagem = aviso("Sem dicas restantes nesta dificuldade.")
    end

    disponiveis = gerar_dicas.reject { |d| @dicas.include?(d) }
    return @mensagem = aviso("Não há mais nada a revelar!") if disponiveis.empty?

    @dicas << disponiveis.sample
    @mensagem = s("💡 Dica revelada! ", :amarelo, :bold) + s("(-12% dos pontos)", :gray)
  end

  def gerar_dicas
    meio = (@min + @max) / 2
    dicas = [
      @secreto.even? ? "É um número PAR" : "É um número ÍMPAR",
      (@secreto % 3).zero? ? "É múltiplo de 3" : "NÃO é múltiplo de 3",
      "A soma dos dígitos é #{@secreto.digits.sum}"
    ]
    dicas << ((@secreto % 5).zero? ? "É múltiplo de 5" : "NÃO é múltiplo de 5") if @dif.maximo >= 50
    dicas << "Tem #{@secreto.to_s.size} dígito(s)" if @dif.maximo >= 100
    if @max - @min >= 4
      dicas << (@secreto <= meio ? "Está entre #{@min} e #{meio}" : "Está entre #{meio + 1} e #{@max}")
    end
    dicas
  end

  # ── Regras ──
  def temperatura(distancia)
    proporcao = distancia / @dif.maximo.to_f
    if distancia <= 1 || proporcao <= 0.02 then ["🔥 FERVENDO", :vermelho]
    elsif proporcao <= 0.06 then ["♨ Quente", :laranja]
    elsif proporcao <= 0.15 then ["☀ Morno", :amarelo]
    elsif proporcao <= 0.30 then ["☁ Frio", :gelo]
    else ["❄ Congelando", :azul]
    end
  end

  def calcular_pontos
    base = 1000 * @dif.multiplicador
    eficiencia = 1.0 - (tentativas_usadas - 1) * 0.6 / @dif.tentativas
    fator_dicas = 1.0 - 0.12 * @dicas.size
    bonus_sequencia = 1.0 + [@sequencia, 5].min * 0.1
    bonus_primeira = tentativas_usadas == 1 ? 2.0 : 1.0
    [(base * eficiencia * fator_dicas * bonus_sequencia * bonus_primeira).round, base / 10].max
  end

  def aviso(texto) = s("⚠ #{texto}", :amarelo)

  # ── Desenho ──
  def desenhar
    limpar_tela
    logo
    cabecalho
    linha
    puts
    vidas
    puts
    barra_intervalo
    puts
    historico
    dicas_reveladas
    puts
    puts "  " + @mensagem if @mensagem
    puts if @mensagem
  end

  def cabecalho
    seq = @sequencia.positive? ? "  " + s("⚡ sequência ×#{@sequencia}", :amarelo) : ""
    puts "  " + s("👤 #{@jogador}", :branco, :bold) + "   " +
         s("◆ #{@dif.nome}", @dif.cor, :bold) + s("  1 a #{@dif.maximo}", :gray) + seq
  end

  def vidas
    cheias = s("♥ " * restantes, :rosa)
    vazias = s("♡ " * @chutes.size, :cinza)
    dicas = s("💡 #{@dif.dicas - @dicas.size}", :amarelo)
    puts "  Tentativas  #{cheias}#{vazias} #{s("#{restantes}/#{@dif.tentativas}", :gray)}    Dicas #{dicas}"
  end

  def celula(valor)
    ((valor - 1) * LARGURA_BARRA / @dif.maximo.to_f).floor.clamp(0, LARGURA_BARRA - 1)
  end

  def barra_intervalo
    marcadores = Array.new(LARGURA_BARRA, " ")
    @chutes.each do |c|
      _, cor = temperatura(c[:distancia])
      marcadores[celula(c[:valor])] = s("▾", cor, :bold)
    end
    marcadores[celula(@secreto)] = s("★", :amarelo, :bold) if @estado != :jogando

    ini = celula(@min)
    fim = celula(@max)
    barra = (0...LARGURA_BARRA).map do |i|
      if i.between?(ini, fim)
        cor = Estilo::PALETA[:roxo].zip(Estilo::PALETA[:ciano]).map { |a, b| (a + (b - a) * i / LARGURA_BARRA.to_f).round }
        s("█", cor)
      else
        s("░", :cinza)
      end
    end.join

    puts "  " + s("Faixa possível", :gray) + "  " + s("#{@min} ··· #{@max}", :bold, :branco)
    puts "    " + marcadores.join
    puts "  " + s("1 ", :gray) + barra + s(" #{@dif.maximo}", :gray)
  end

  def historico
    return puts("  " + s("Nenhum chute ainda. Boa sorte!", :gray, :italic)) if @chutes.empty?

    itens = @chutes.map do |c|
      if c[:distancia].zero?
        s(" #{c[:valor]} ✔ ", :verde, :bold)
      else
        _, cor = temperatura(c[:distancia])
        seta = c[:valor] < @secreto ? "↑" : "↓"
        s("#{c[:valor]}#{seta}", cor)
      end
    end
    puts "  " + s("Chutes", :gray) + "  " + itens.join(s("  ·  ", :cinza))
  end

  def dicas_reveladas
    return if @dicas.empty?

    puts
    @dicas.each { |d| puts "  " + s("💡 ", :amarelo) + s(d, :amarelo, :italic) }
  end

  # ── Finais ──
  def celebrar
    fogos
    puts
    puts "  " + gradiente("★  V O C Ê   A C E R T O U !  ★", PALETA[:amarelo], PALETA[:rosa])
    puts
    puts "  O número secreto era #{s(@secreto, :verde, :bold)} — " \
         "descoberto em #{s(tentativas_usadas, :bold)} tentativa(s)."
    puts "  " + s("🎯 De primeira! Pontos em dobro!", :amarelo, :bold) if tentativas_usadas == 1
    puts "  Pontuação: " + s("#{@pontos} pts", :amarelo, :bold)
  end

  def lamentar
    puts
    if @estado == :desistiu
      puts "  " + s("🏳  Você desistiu.", :gelo, :bold)
    else
      puts "  " + s("💀 Fim das tentativas!", :vermelho, :bold)
    end
    puts "  O número secreto era #{s(@secreto, :amarelo, :bold)}."
    perto = @chutes.min_by { |c| c[:distancia] }
    puts "  Seu chute mais próximo: #{s(perto[:valor], :bold)} (faltaram #{perto[:distancia]})" if perto
  end

  def fogos
    return unless Estilo::ATIVO

    simbolos = %w[✦ ✧ ★ ✶ · • *]
    cores = %i[rosa roxo azul ciano verde amarelo laranja]
    cursor(false)
    10.times do |quadro|
      5.times do
        puts "  " + Array.new(48) { rand < 0.18 ? s(simbolos.sample, cores.sample, :bold) : " " }.join
      end
      $stdout.flush
      pausa(0.09)
      print "\e[5A" unless quadro == 9
    end
  ensure
    cursor(true)
  end
end

# ───────────────────────────── Telas ─────────────────────────────
class Jogo
  def initialize
    @jogador = nil
    @sequencia = 0
    @vitorias = 0
    @partidas = 0
  end

  def iniciar
    boas_vindas
    menu
  rescue Interrupt
    despedida
  ensure
    cursor(true)
  end

  private

  def boas_vindas
    limpar_tela
    logo
    digitar("  Olá, aventureiro! Eu pensei em um número...", 0.02)
    puts
    nome = ler("Qual é o seu nome?")
    @jogador = nome.empty? ? "Anônimo" : nome[0, 20]
  end

  def menu
    loop do
      limpar_tela
      logo
      puts "  Bem-vindo(a), " + s(@jogador, :rosa, :bold) + "!"
      placar
      linha
      puts
      opcao(1, "Jogar")
      opcao(2, "Recordes")
      opcao(3, "Como jogar")
      opcao(0, "Sair")
      puts
      case ler
      when "1", "" then ciclo_de_partidas
      when "2" then recordes
      when "3" then como_jogar
      when "0", "s", "q" then return despedida
      end
    end
  end

  def placar
    return if @partidas.zero?

    puts "  " + s("Sessão: #{@vitorias}/#{@partidas} vitórias", :gray) +
         (@sequencia.positive? ? "  " + s("⚡ sequência ×#{@sequencia}", :amarelo) : "")
  end

  def escolher_dificuldade
    limpar_tela
    logo
    titulo "Escolha a dificuldade"
    DIFICULDADES.each_with_index do |d, i|
      puts "   " + s("[#{i + 1}]", :roxo, :bold) + " " + s(d.nome.ljust(8), d.cor, :bold) +
           s("1 a #{d.maximo.to_s.ljust(5)}", :branco) +
           s("#{d.tentativas.to_s.rjust(2)} tentativas  #{d.dicas} dica(s)  ×#{d.multiplicador} pts", :gray)
    end
    puts
    opcao(0, "Voltar")
    puts
    loop do
      escolha = ler
      return nil if escolha == "0"

      indice = escolha.to_i - 1
      return DIFICULDADES[indice] if escolha.match?(/\A\d\z/) && indice.between?(0, DIFICULDADES.size - 1)

      puts "  " + s("⚠ Escolha um número de 1 a #{DIFICULDADES.size}.", :amarelo)
    end
  end

  def ciclo_de_partidas
    dificuldade = escolher_dificuldade or return
    loop do
      partida = Partida.new(@jogador, dificuldade, @sequencia).jogar
      registrar(partida, dificuldade)
      puts
      linha
      opcao("Enter", "Jogar de novo")
      opcao("t", "Trocar dificuldade")
      opcao("m", "Menu")
      case ler.downcase
      when "m" then return
      when "t" then dificuldade = escolher_dificuldade or return
      end
    end
  end

  def registrar(partida, dificuldade)
    @partidas += 1
    unless partida.venceu?
      puts "  " + s("A sequência de vitórias foi zerada.", :gray) if @sequencia.positive?
      @sequencia = 0
      return
    end

    @vitorias += 1
    @sequencia += 1
    posicao = Recordes.registrar(
      "nome" => @jogador, "pontos" => partida.pontos, "dificuldade" => dificuldade.nome,
      "tentativas" => partida.tentativas_usadas, "data" => Time.now.strftime("%d/%m/%Y")
    )
    return unless posicao

    medalha = { 1 => "🥇", 2 => "🥈", 3 => "🥉" }.fetch(posicao, "🏆")
    texto = posicao == 1 ? "NOVO RECORDE ABSOLUTO!" : "Você entrou no ranking em #{posicao}º lugar!"
    puts "  " + s("#{medalha} #{texto}", :amarelo, :bold)
  end

  def recordes
    limpar_tela
    logo
    titulo "🏆 Hall da Fama"
    lista = Recordes.todos
    if lista.empty?
      puts "  " + s("Ainda não há recordes. Seja o primeiro!", :gray, :italic)
    else
      puts "  " + s("#    Jogador               Pontos   Nível     Tent.  Data", :gray)
      linha(62)
      lista.each_with_index do |r, i|
        cor = [:amarelo, :branco, :laranja][i] || :gray
        pos = i < 3 ? %w[🥇 🥈 🥉][i] + "  " : (i + 1).to_s.rjust(2).ljust(4)
        puts "  " + pos + " " +
             s(r["nome"].to_s[0, 20].ljust(20), cor, :bold) + " " +
             s(r["pontos"].to_s.rjust(7), :amarelo) + "   " +
             r["dificuldade"].to_s.ljust(9) + " " +
             r["tentativas"].to_s.rjust(4) + "   " + s(r["data"], :gray)
      end
    end
    puts
    aguardar_enter
  end

  def como_jogar
    limpar_tela
    logo
    titulo "Como jogar"
    [
      ["🎯", "Eu sorteio um número secreto. Você tenta adivinhar."],
      ["↕ ", "A cada chute eu digo se o número é MAIOR ou MENOR."],
      ["🌡 ", "A temperatura mostra o quão perto você está:"],
      ["  ", "#{s('❄ Congelando', :azul)} → #{s('☁ Frio', :gelo)} → #{s('☀ Morno', :amarelo)} → #{s('♨ Quente', :laranja)} → #{s('🔥 FERVENDO', :vermelho)}"],
      ["📏", "A barra colorida mostra a faixa onde o número ainda pode estar."],
      ["💡", "Digite #{s('d', :roxo, :bold)} para revelar uma dica (custa 12% dos pontos)."],
      ["♥ ", "Chutes repetidos ou fora da faixa não gastam tentativas."],
      ["⚡", "Vitórias seguidas dão bônus de +10% cada (até +50%)."],
      ["🥇", "Acertar de primeira dobra a pontuação!"]
    ].each { |icone, texto| puts "  #{icone}  #{texto}" }
    puts
    aguardar_enter
  end

  def despedida
    puts
    puts
    puts "  " + gradiente("Obrigado por jogar! Até a próxima. 👋", PALETA[:ciano], PALETA[:rosa])
    puts
    exit
  end
end

Jogo.new.iniciar if $PROGRAM_NAME == __FILE__
