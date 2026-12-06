
# ============================================================
# TESTE DE INICIALIZACAO DE CONTAINERS
# Docker VMM x WSL2
# ============================================================

$ErrorActionPreference = "Stop"

# 1. CARREGAR CONFIGURACOES GERAIS

. (Join-Path $PSScriptRoot "00-config.ps1")

# 2. CONFIGURACOES DO TESTE

$DuracaoContainer = 60
$MaxTentativas = 3

Write-Host ""
Write-Host "=========================================="
Write-Host " TESTE DE INICIALIZACAO"
Write-Host " Backend: $Backend"
Write-Host " Repeticoes validas desejadas: $Repeticoes"
Write-Host " Imagem: $Imagem"
Write-Host "=========================================="

# 3. VALIDAR DISPONIBILIDADE DO DOCKER

Testar-Docker

# 4. EXECUTAR AS REPETICOES

$Repeticao = 0

while ($Repeticao -lt $Repeticoes) {

    $RepeticaoAtual = $Repeticao + 1
    $Tentativa = 0
    $Concluida = $false

    while (-not $Concluida -and $Tentativa -lt $MaxTentativas) {

        $Tentativa++

        $Container = "teste-start-$PID-$RepeticaoAtual-$Tentativa"

        $DataHora = Get-Date
        $Cronometro = $null
        $Tempo = $null
        $Estado = "Nao confirmado"
        $CodigoSaida = -1
        $Sucesso = $false
        $Erro = ""
        $Saida = ""

        Write-Host ""
        Write-Host "Repeticao $RepeticaoAtual/$Repeticoes - Tentativa $Tentativa/$MaxTentativas"

        try {

            # ------------------------------------------------
            # INICIAR CRONOMETRO E CONTAINER
            # ------------------------------------------------

            $Cronometro = [System.Diagnostics.Stopwatch]::StartNew()

            $Saida = & docker run -d `
                --name $Container `
                "--cpus=$LimiteCPU" `
                "--memory=$LimiteMemoria" `
                $Imagem `
                sleep $DuracaoContainer 2>&1

            $CodigoSaida = $LASTEXITCODE

            $Cronometro.Stop()

            # ------------------------------------------------
            # VALIDAR INICIALIZACAO
            # ------------------------------------------------

            if ($CodigoSaida -ne 0) {
                throw "Falha ao iniciar container: $Saida"
            }

            $Tempo = [math]::Round(
                $Cronometro.Elapsed.TotalSeconds, 4
            )

            # ------------------------------------------------
            # CONFIRMAR ESTADO RUNNING
            # ------------------------------------------------

            $Estado = (
                & docker inspect -f '{{.State.Running}}' $Container 2>&1 |
                Out-String
            ).Trim()

            $CodigoInspect = $LASTEXITCODE

            if ($CodigoInspect -ne 0) {
                throw "Nao foi possivel consultar o estado do container."
            }

            if ($Estado -ne "true") {
                throw "Container nao confirmou estado Running."
            }

            $Sucesso = $true
            $Concluida = $true

            Write-Host "Estado: Running"
            Write-Host "Tempo de inicializacao: $Tempo segundos"

        }
        catch {

            $Erro = $_.Exception.Message

            Write-Warning "Falha na tentativa $Tentativa : $Erro"

        }
        finally {

            # ------------------------------------------------
            # REMOVER CONTAINER
            # ------------------------------------------------

            & docker rm -f $Container *> $null

        }

        # ----------------------------------------------------
        # SALVAR RESULTADO
        # ----------------------------------------------------

        $Dados = @{

            DataHora = $DataHora.ToString("s")

            Backend = $Backend

            Repeticao = $RepeticaoAtual

            Tentativa = $Tentativa

            Container = $Container

            Estado = $Estado

            TempoInicializacaoSegundos = $Tempo

            LimiteCPU = $LimiteCPU

            LimiteMemoria = $LimiteMemoria

            ExitCode = $CodigoSaida

            Sucesso = $Sucesso

            Erro = $Erro
        }

        Adicionar-Resultado "inicializacao.csv" $Dados

        if ($Sucesso) {

            $Repeticao++

            Write-Host "Repeticao valida $Repeticao/$Repeticoes registrada."

        }
        else {

            Write-Warning "A repeticao nao foi contabilizada como valida."

        }

    }

    # Se todas as tentativas falharem, interromper o teste.
    if (-not $Concluida) {

        throw "Nao foi possivel concluir a repeticao $RepeticaoAtual apos $MaxTentativas tentativas. Verifique o CSV e o Docker."

    }
}

# 5. FINALIZACAO

Write-Host ""
Write-Host "=========================================="
Write-Host " TESTE DE INICIALIZACAO CONCLUIDO"
Write-Host " Backend: $Backend"
Write-Host " Repeticoes validas: $Repeticao"
Write-Host " Resultado: $PastaResultados\inicializacao.csv"
Write-Host "=========================================="
