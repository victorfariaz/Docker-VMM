
# ============================================================
# concorrencia.ps1
# Teste de concorrencia: Docker VMM x WSL2
# ============================================================

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "00-config.ps1")

# Quantidade fixa de containers em todas as condicoes
$QuantidadeContainers = 4

# Niveis de concorrencia avaliados
$NiveisConcorrencia = @(1, 4)

Write-Host ""
Write-Host "============================================"
Write-Host " TESTE DE CONCORRENCIA"
Write-Host " Backend: $Backend"
Write-Host " Containers por condicao: $QuantidadeContainers"
Write-Host " Repeticoes: $Repeticoes"
Write-Host "============================================"
Write-Host ""

foreach ($concorrencia in $NiveisConcorrencia) {

    for ($rep = 1; $rep -le $Repeticoes; $rep++) {

        $nomes = @()
        $codigos = @()
        $resultados = @()

        $falha = $false
        $erro = ""

        $tempoTotal = 0

        Write-Host "Concorrencia $concorrencia | Repeticao $rep/$Repeticoes"

        try {

            # ------------------------------------------------
            # 1. CRIAR OS QUATRO CONTAINERS
            # ------------------------------------------------

            for ($n = 1; $n -le $QuantidadeContainers; $n++) {

                $nome = "conc-$PID-$concorrencia-$rep-$n"

                $nomes += $nome

                $argumentos = @(
                    "create",
                    "--name", $nome,
                    "--cpus=$LimiteCPU",
                    "--memory=$LimiteMemoria",
                    $Imagem,
                    "bash",
                    "-lc",
                    "sysbench cpu --cpu-max-prime=20000 --threads=1 --time=10 run"
                )

                $saida = & docker @argumentos 2>&1

                if ($LASTEXITCODE -ne 0) {
                    throw "Falha ao criar o container $nome. $saida"
                }
            }

            # ------------------------------------------------
            # 2. EXECUTAR CONFORME O NIVEL DE CONCORRENCIA
            # ------------------------------------------------

            $cronometro = [System.Diagnostics.Stopwatch]::StartNew()

            if ($concorrencia -eq 1) {

                # Uma tarefa por vez:
                # os quatro containers executam sequencialmente

                foreach ($nome in $nomes) {

                    $saidaStart = & docker start $nome 2>&1

                    if ($LASTEXITCODE -ne 0) {
                        throw "Falha ao iniciar $nome. $saidaStart"
                    }

                    $codigo = & docker wait $nome 2>&1

                    if ($LASTEXITCODE -ne 0) {
                        throw "Falha ao aguardar $nome. $codigo"
                    }

                    $codigos += [int]$codigo
                }

            }
            else {

                # Quatro tarefas simultaneas:
                # os quatro containers sao iniciados juntos

                $saidaStart = & docker start @nomes 2>&1

                if ($LASTEXITCODE -ne 0) {
                    throw "Falha ao iniciar os containers. $saidaStart"
                }

                # Aguardar a conclusao dos quatro containers

                foreach ($nome in $nomes) {

                    $codigo = & docker wait $nome 2>&1

                    if ($LASTEXITCODE -ne 0) {
                        throw "Falha ao aguardar $nome. $codigo"
                    }

                    $codigos += [int]$codigo
                }
            }

            $cronometro.Stop()

            $tempoTotal = $cronometro.Elapsed.TotalSeconds

            # ------------------------------------------------
            # 3. COLETAR OS RESULTADOS DO SYSBENCH
            # ------------------------------------------------

            foreach ($nome in $nomes) {

                $log = & docker logs $nome 2>&1

                if ($LASTEXITCODE -ne 0) {
                    throw "Falha ao obter logs do container $nome."
                }

                $texto = $log | Out-String

                $eventosSegundo = Obter-Numero `
                    -Texto $texto `
                    -Padrao '(?m)^\s*events per second:\s*([\d.,]+)'

                $totalEventos = Obter-Numero `
                    -Texto $texto `
                    -Padrao '(?m)^\s*total number of events:\s*([\d.,]+)'

                $latenciaMedia = Obter-Numero `
                    -Texto $texto `
                    -Padrao '(?m)^\s*avg:\s*([\d.,]+)'

                $latenciaP95 = Obter-Numero `
                    -Texto $texto `
                    -Padrao '(?m)^\s*95th percentile:\s*([\d.,]+)'

                if (
                    $null -eq $eventosSegundo -or
                    $null -eq $totalEventos -or
                    $null -eq $latenciaMedia -or
                    $null -eq $latenciaP95
                ) {
                    throw "Nao foi possivel extrair todas as metricas do Sysbench em $nome."
                }

                $resultados += [pscustomobject]@{
                    Container = $nome
                    EventosPorSegundo = $eventosSegundo
                    TotalEventos = $totalEventos
                    LatenciaMediaMs = $latenciaMedia
                    LatenciaP95Ms = $latenciaP95
                }
            }

        }
        catch {

            $falha = $true
            $erro = $_.Exception.Message

            if ($null -ne $cronometro -and $cronometro.IsRunning) {
                $cronometro.Stop()
                $tempoTotal = $cronometro.Elapsed.TotalSeconds
            }

            Write-Host "ERRO: $erro" -ForegroundColor Red
        }
        finally {

            # ------------------------------------------------
            # 4. REMOVER OS CONTAINERS
            # ------------------------------------------------

            if ($nomes.Count -gt 0) {

                & docker rm -f @nomes *> $null

            }
        }

        # ----------------------------------------------------
        # 5. CALCULAR METRICAS AGREGADAS
        # ----------------------------------------------------

        $totalEventosGeral = 0
        $somaEventosSegundo = 0
        $somaLatenciaMedia = 0
        $somaLatenciaP95 = 0

        foreach ($resultado in $resultados) {

            $totalEventosGeral += $resultado.TotalEventos
            $somaEventosSegundo += $resultado.EventosPorSegundo
            $somaLatenciaMedia += $resultado.LatenciaMediaMs
            $somaLatenciaP95 += $resultado.LatenciaP95Ms
        }

        $quantidadeResultados = $resultados.Count

        if ($quantidadeResultados -gt 0) {

            $mediaEventosSegundo = $somaEventosSegundo / $quantidadeResultados
            $mediaLatencia = $somaLatenciaMedia / $quantidadeResultados
            $mediaP95 = $somaLatenciaP95 / $quantidadeResultados

        }
        else {

            $mediaEventosSegundo = $null
            $mediaLatencia = $null
            $mediaP95 = $null
        }

        # ----------------------------------------------------
        # 6. VALIDAR A REPETICAO
        # ----------------------------------------------------

        $sucesso = (
            -not $falha -and
            $codigos.Count -eq $QuantidadeContainers -and
            @($codigos | Where-Object { $_ -ne 0 }).Count -eq 0 -and
            $resultados.Count -eq $QuantidadeContainers
        )

        # ----------------------------------------------------
        # 7. SALVAR RESULTADOS
        # ----------------------------------------------------

        Adicionar-Resultado "concorrencia.csv" @{

            DataHora = (Get-Date).ToString("s")

            Backend = $Backend

            QuantidadeContainers = $QuantidadeContainers

            TarefasSimultaneas = $concorrencia

            Repeticao = $rep

            TempoTotalSegundos = [math]::Round($tempoTotal, 3)

            TotalEventos = $totalEventosGeral

            MediaEventosPorSegundo = if ($null -ne $mediaEventosSegundo) {
                [math]::Round($mediaEventosSegundo, 3)
            } else { $null }

            SomaEventosPorSegundo = [math]::Round($somaEventosSegundo, 3)

            LatenciaMediaMs = if ($null -ne $mediaLatencia) {
                [math]::Round($mediaLatencia, 3)
            } else { $null }

            LatenciaP95Ms = if ($null -ne $mediaP95) {
                [math]::Round($mediaP95, 3)
            } else { $null }

            CodigosSaida = ($codigos -join ";")

            Sucesso = $sucesso

            Erro = $erro
        }

        # ----------------------------------------------------
        # 8. MOSTRAR RESULTADO
        # ----------------------------------------------------

        Write-Host "Containers: $QuantidadeContainers"
        Write-Host "Concorrencia: $concorrencia"
        Write-Host "Tempo total: $([math]::Round($tempoTotal, 3)) segundos"
        Write-Host "Total de eventos: $totalEventosGeral"
        Write-Host "Media de eventos/s: $mediaEventosSegundo"
        Write-Host "Sucesso: $sucesso"
        Write-Host "--------------------------------------------"

    }
}

Write-Host ""
Write-Host "============================================"
Write-Host " TESTE DE CONCORRENCIA CONCLUIDO"
Write-Host " Resultado: resultados\concorrencia.csv"
Write-Host "============================================"
