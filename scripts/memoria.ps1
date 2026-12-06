
# ============================================================
# memoria.ps1
# Teste de desempenho de memoria
# Docker VMM x WSL2
# Ferramenta: Sysbench Memory
# ============================================================

$ErrorActionPreference = "Stop"

# 1. CARREGAR CONFIGURACOES GERAIS

. (Join-Path $PSScriptRoot "00-config.ps1")

# 2. CONFIGURACOES DO TESTE

$Bloco = "1K"
$TotalTransferir = "1G"
$TotalTransferirMiB = 1024
$Threads = 1
$MaxTentativas = 3

Write-Host ""
Write-Host "=========================================="
Write-Host " TESTE DE MEMORIA - SYSBENCH"
Write-Host " Backend: $Backend"
Write-Host " Bloco: $Bloco"
Write-Host " Total por teste: $TotalTransferir"
Write-Host " Threads: $Threads"
Write-Host " Repeticoes validas: $Repeticoes"
Write-Host "=========================================="

# 3. VALIDAR DOCKER E IMAGEM

Testar-Docker

# 4. EXECUTAR LEITURA E ESCRITA

foreach ($Operacao in @("read", "write")) {

    if ($Operacao -eq "read") {
        $NomeOperacao = "Leitura"
    }
    else {
        $NomeOperacao = "Escrita"
    }

    Write-Host ""
    Write-Host "=========================================="
    Write-Host " Operacao: $NomeOperacao"
    Write-Host "=========================================="

    $Repeticao = 0

    while ($Repeticao -lt $Repeticoes) {

        $RepeticaoAtual = $Repeticao + 1
        $Tentativa = 0
        $Concluida = $false

        while (-not $Concluida -and $Tentativa -lt $MaxTentativas) {

            $Tentativa++

            $NomeContainer = "bench-mem-$PID-$Operacao-$RepeticaoAtual-$Tentativa"

            $DataHora = Get-Date

            $Cronometro = [System.Diagnostics.Stopwatch]::StartNew()

            $Resultado = $null

            $Taxa = $null
            $TotalTransferido = $null
            $TempoSysbench = $null

            $Sucesso = $false
            $Erro = ""

            Write-Host ""
            Write-Host "Operacao $NomeOperacao | Repeticao $RepeticaoAtual/$Repeticoes | Tentativa $Tentativa/$MaxTentativas"

            try {

                # --------------------------------------------
                # EXECUTAR SYSBENCH MEMORY
                # --------------------------------------------

                $Comando = "sysbench memory --memory-block-size=$Bloco --memory-total-size=$TotalTransferir --memory-oper=$Operacao --threads=$Threads run"

                $Resultado = Executar-Container `
                    -Nome $NomeContainer `
                    -Comando $Comando

                if ($Resultado.ExitCode -ne 0) {
                    throw "Erro na execucao do Sysbench: $($Resultado.Output)"
                }

                $Texto = $Resultado.Output

                # --------------------------------------------
                # EXTRAIR TOTAL TRANSFERIDO
                # --------------------------------------------

                $TotalTransferido = Obter-Numero `
                    -Texto $Texto `
                    -Padrao '([0-9.,]+)\s*MiB transferred'

                # --------------------------------------------
                # EXTRAIR TAXA DE TRANSFERENCIA
                # --------------------------------------------

                $Taxa = Obter-Numero `
                    -Texto $Texto `
                    -Padrao '\(([0-9.,]+)\s*MiB/sec\)'

                # --------------------------------------------
                # EXTRAIR TEMPO TOTAL
                # --------------------------------------------

                $TempoSysbench = Obter-Numero `
                    -Texto $Texto `
                    -Padrao 'total time:\s*([0-9.,]+)s'

                # --------------------------------------------
                # VALIDAR RESULTADOS
                # --------------------------------------------

                if (
                    $null -eq $TotalTransferido -or
                    $null -eq $Taxa -or
                    $null -eq $TempoSysbench
                ) {
                    throw "Nao foi possivel extrair as metricas da saida do Sysbench: $Texto"
                }

                $Sucesso = $true
                $Concluida = $true

            }
            catch {

                $Erro = $_.Exception.Message

                Write-Warning "Falha na tentativa $Tentativa : $Erro"

            }
            finally {

                $Cronometro.Stop()

            }

            # -----------------------------------------------
            # SALVAR RESULTADO
            # -----------------------------------------------

            $Dados = @{

                DataHora = $DataHora.ToString("s")

                Backend = $Backend

                Repeticao = $RepeticaoAtual

                Tentativa = $Tentativa

                Operacao = $NomeOperacao

                Bloco = $Bloco

                TotalTransferir = $TotalTransferir

                TotalTransferidoMiB = $TotalTransferido

                Threads = $Threads

                TempoSysbenchSegundos = $TempoSysbench

                TempoParedeSegundos = [math]::Round(
                    $Cronometro.Elapsed.TotalSeconds, 3
                )

                TaxaMiBPorSegundo = $Taxa

                ExitCode = if ($null -ne $Resultado) {
                    $Resultado.ExitCode
                }
                else {
                    -1
                }

                Sucesso = $Sucesso

                Erro = $Erro
            }

            Adicionar-Resultado "memoria.csv" $Dados

            # -----------------------------------------------
            # EXIBIR RESULTADO
            # -----------------------------------------------

            if ($Sucesso) {

                Write-Host ""
                Write-Host "Repeticao concluida com sucesso."
                Write-Host "Operacao: $NomeOperacao"
                Write-Host "Total transferido: $TotalTransferido MiB"
                Write-Host "Taxa: $Taxa MiB/s"
                Write-Host "Tempo Sysbench: $TempoSysbench segundos"

            }
            else {

                Write-Warning "Repeticao invalida. Consulte o CSV."

            }

        }

        # Se todas as tentativas falharem, interromper o teste.

        if (-not $Concluida) {

            throw "Nao foi possivel concluir a repeticao $RepeticaoAtual da operacao $NomeOperacao apos $MaxTentativas tentativas."

        }

        $Repeticao++

    }
}

# 5. FINALIZACAO

Write-Host ""
Write-Host "=========================================="
Write-Host " TESTE DE MEMORIA CONCLUIDO"
Write-Host " Backend: $Backend"
Write-Host " Repeticoes validas de leitura: $Repeticoes"
Write-Host " Repeticoes validas de escrita: $Repeticoes"
Write-Host " Resultado: $PastaResultados\memoria.csv"
Write-Host "=========================================="
