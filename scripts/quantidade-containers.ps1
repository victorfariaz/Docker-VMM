
# ============================================================
# TESTE DE QUANTIDADE DE CONTAINERS
# Docker VMM x WSL2
# ============================================================

$ErrorActionPreference = "Stop"

# 1. CARREGAR CONFIGURACOES GERAIS

. (Join-Path $PSScriptRoot "00-config.ps1")

# 2. CONFIGURACOES DO EXPERIMENTO

$Quantidades = @(1, 2, 4, 8)

$DuracaoContainer = 60

$TempoMaximoInicializacao = 30

$IntervaloVerificacaoMs = 200

$MaxTentativas = 3

Write-Host ""
Write-Host "=========================================="
Write-Host " TESTE DE QUANTIDADE DE CONTAINERS"
Write-Host " Backend: $Backend"
Write-Host " Repeticoes validas: $Repeticoes"
Write-Host " Quantidades: $($Quantidades -join ', ')"
Write-Host "=========================================="

# 3. VALIDAR DOCKER E IMAGEM

Testar-Docker

# 4. EXECUTAR EXPERIMENTO

foreach ($Quantidade in $Quantidades) {

    Write-Host ""
    Write-Host "=========================================="
    Write-Host " Quantidade: $Quantidade containers"
    Write-Host "=========================================="

    $Repeticao = 0

    while ($Repeticao -lt $Repeticoes) {

        $RepeticaoAtual = $Repeticao + 1

        $Tentativa = 0

        $Concluida = $false

        while (-not $Concluida -and $Tentativa -lt $MaxTentativas) {

            $Tentativa++

            $Nomes = @()

            $Inicio = Get-Date

            $Cronometro = $null

            $TempoInicializacao = $null

            $Ativos = 0

            $Sucesso = $false

            $Erro = ""

            Write-Host ""
            Write-Host "Quantidade $Quantidade | Repeticao $RepeticaoAtual/$Repeticoes | Tentativa $Tentativa/$MaxTentativas"

            try {

                # --------------------------------------------
                # INICIAR CRONOMETRO
                # --------------------------------------------

                $Cronometro = [System.Diagnostics.Stopwatch]::StartNew()

                # --------------------------------------------
                # CRIAR CONTAINERS
                # --------------------------------------------

                for ($N = 1; $N -le $Quantidade; $N++) {

                    $Nome = "qtd-$PID-$Quantidade-$RepeticaoAtual-$Tentativa-$N"

                    $Nomes += $Nome

                    $Saida = & docker run -d `
                        --name $Nome `
                        "--cpus=$LimiteCPU" `
                        "--memory=$LimiteMemoria" `
                        $Imagem `
                        sleep $DuracaoContainer 2>&1

                    if ($LASTEXITCODE -ne 0) {
                        throw "Falha ao criar o container $Nome : $Saida"
                    }
                }

                # --------------------------------------------
                # CONFIRMAR CONTAINERS ATIVOS
                # --------------------------------------------

                do {

                    $Ativos = 0

                    foreach ($Nome in $Nomes) {

                        $Estado = & docker inspect `
                            -f '{{.State.Running}}' `
                            $Nome 2>$null

                        if ($LASTEXITCODE -eq 0 -and $Estado -eq "true") {

                            $Ativos++

                        }
                    }

                    if ($Ativos -eq $Quantidade) {
                        break
                    }

                    Start-Sleep -Milliseconds $IntervaloVerificacaoMs

                } while (
                    $Cronometro.Elapsed.TotalSeconds -lt $TempoMaximoInicializacao
                )

                # --------------------------------------------
                # FINALIZAR CRONOMETRO
                # --------------------------------------------

                $Cronometro.Stop()

                $TempoInicializacao = [math]::Round(
                    $Cronometro.Elapsed.TotalSeconds, 3
                )

                # --------------------------------------------
                # VALIDAR RESULTADO
                # --------------------------------------------

                if ($Ativos -ne $Quantidade) {

                    throw "Apenas $Ativos de $Quantidade containers foram confirmados como ativos."

                }

                if ($TempoInicializacao -ge $TempoMaximoInicializacao) {

                    throw "Tempo maximo de inicializacao ultrapassado."

                }

                $Sucesso = $true

                $Concluida = $true

                Write-Host "Todos os containers estao ativos."
                Write-Host "Containers confirmados: $Ativos"
                Write-Host "Tempo de inicializacao: $TempoInicializacao segundos"

                # --------------------------------------------
                # MANTER CONTAINERS ATIVOS
                # --------------------------------------------

                Start-Sleep -Seconds 5

            }
            catch {

                $Erro = $_.Exception.Message

                Write-Warning "Falha na tentativa $Tentativa : $Erro"

                if ($null -ne $Cronometro) {

                    if ($Cronometro.IsRunning) {
                        $Cronometro.Stop()
                    }

                    if ($null -eq $TempoInicializacao) {

                        $TempoInicializacao = [math]::Round(
                            $Cronometro.Elapsed.TotalSeconds, 3
                        )

                    }
                }

            }
            finally {

                # --------------------------------------------
                # REMOVER CONTAINERS
                # --------------------------------------------

                if ($Nomes.Count -gt 0) {

                    & docker rm -f $Nomes *> $null

                }

            }

            # -----------------------------------------------
            # SALVAR RESULTADO
            # -----------------------------------------------

            $Dados = @{

                DataHora = $Inicio.ToString("s")

                Backend = $Backend

                QuantidadeSolicitada = $Quantidade

                Repeticao = $RepeticaoAtual

                Tentativa = $Tentativa

                ContainersAtivosConfirmados = $Ativos

                TempoInicializacaoSegundos = $TempoInicializacao

                Sucesso = $Sucesso

                Erro = $Erro

            }

            Adicionar-Resultado "quantidade_containers.csv" $Dados

            if ($Sucesso) {

                $Repeticao++

                Write-Host "Repeticao valida $Repeticao/$Repeticoes registrada."

            }
            else {

                Write-Warning "Repeticao invalida. Consulte o CSV."

            }

        }

        # INTERROMPER SE TODAS AS TENTATIVAS FALHAREM

        if (-not $Concluida) {

            throw "Nao foi possivel concluir a repeticao $RepeticaoAtual para $Quantidade containers apos $MaxTentativas tentativas."

        }
    }
}

# 5. FINALIZACAO

Write-Host ""
Write-Host "=========================================="
Write-Host " TESTE DE QUANTIDADE DE CONTAINERS CONCLUIDO"
Write-Host " Backend: $Backend"
Write-Host " Repeticoes por quantidade: $Repeticoes"
Write-Host " Resultado: $PastaResultados\quantidade_containers.csv"
Write-Host "=========================================="
