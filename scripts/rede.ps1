
# ============================================================
# rede.ps1
# Teste de desempenho de rede interna Docker
# Docker VMM x WSL2
# Ferramenta: iperf3
# ============================================================

$ErrorActionPreference = "Stop"

# 1. CARREGAR CONFIGURACOES GERAIS

. (Join-Path $PSScriptRoot "00-config.ps1")

# 2. CONFIGURACOES DO TESTE

$Duracao = 10
$MaxTentativas = 3
$IntervaloServidor = 1

$Rede = "iperf-net-$PID"
$Servidor = "iperf-server-$PID"

Write-Host ""
Write-Host "=========================================="
Write-Host " TESTE DE REDE INTERNA DOCKER"
Write-Host " Backend: $Backend"
Write-Host " Repeticoes validas: $Repeticoes"
Write-Host " Duracao: $Duracao segundos"
Write-Host " Ferramenta: iperf3"
Write-Host "=========================================="

# 3. VALIDAR DOCKER E IMAGEM

Testar-Docker

# 4. CRIAR REDE E SERVIDOR

try {

    Write-Host ""
    Write-Host "Criando rede Docker..."

    & docker network create $Rede | Out-Null

    if ($LASTEXITCODE -ne 0) {
        throw "Nao foi possivel criar a rede Docker."
    }

    Write-Host "Rede criada: $Rede"

    # --------------------------------------------------------
    # INICIAR SERVIDOR IPERF3
    # --------------------------------------------------------

    Write-Host "Iniciando servidor iperf3..."

    $SaidaServidor = & docker run -d `
        --name $Servidor `
        --network $Rede `
        "--cpus=$LimiteCPU" `
        "--memory=$LimiteMemoria" `
        $Imagem `
        iperf3 -s 2>&1

    if ($LASTEXITCODE -ne 0) {
        throw "Nao foi possivel iniciar o servidor: $SaidaServidor"
    }

    # --------------------------------------------------------
    # AGUARDAR SERVIDOR FICAR ATIVO
    # --------------------------------------------------------

    $ServidorPronto = $false

    for ($i = 1; $i -le 15; $i++) {

        $Estado = & docker inspect `
            -f '{{.State.Running}}' `
            $Servidor 2>$null

        if ($LASTEXITCODE -eq 0 -and $Estado -eq "true") {

            $ServidorPronto = $true
            break

        }

        Start-Sleep -Seconds $IntervaloServidor

    }

    if (-not $ServidorPronto) {
        throw "Servidor iperf3 nao ficou ativo."
    }

    Write-Host "Servidor iperf3 ativo."

    # ========================================================
    # 5. EXECUTAR REPETICOES
    # ========================================================

    $Repeticao = 0

    while ($Repeticao -lt $Repeticoes) {

        $RepeticaoAtual = $Repeticao + 1

        $Tentativa = 0

        $Concluida = $false

        while (-not $Concluida -and $Tentativa -lt $MaxTentativas) {

            $Tentativa++

            $Inicio = Get-Date

            $Cronometro = [System.Diagnostics.Stopwatch]::StartNew()

            $Resultado = $null

            $ThroughputRecebido = $null
            $ThroughputEnviado = $null
            $Retransmissoes = $null
            $TempoIperf = $null

            $Sucesso = $false
            $Erro = ""

            Write-Host ""
            Write-Host "Repeticao $RepeticaoAtual/$Repeticoes | Tentativa $Tentativa/$MaxTentativas"

            try {

                # ------------------------------------------------
                # EXECUTAR CLIENTE IPERF3
                # ------------------------------------------------

                $Saida = & docker run --rm `
                    --network $Rede `
                    "--cpus=$LimiteCPU" `
                    "--memory=$LimiteMemoria" `
                    $Imagem `
                    iperf3 -c $Servidor -t $Duracao -J 2>&1

                $Codigo = $LASTEXITCODE

                $Texto = ($Saida | Out-String).Trim()

                if ($Codigo -ne 0) {
                    throw "Erro no cliente iperf3: $Texto"
                }

                # ------------------------------------------------
                # INTERPRETAR JSON
                # ------------------------------------------------

                $Json = $Texto | ConvertFrom-Json -ErrorAction Stop

                if ($null -eq $Json.end.sum_received.bits_per_second) {
                    throw "Throughput recebido nao encontrado no resultado."
                }

                if ($null -eq $Json.end.sum_sent.bits_per_second) {
                    throw "Throughput enviado nao encontrado no resultado."
                }

                $ThroughputRecebido = [math]::Round(
                    $Json.end.sum_received.bits_per_second / 1000000, 3
                )

                $ThroughputEnviado = [math]::Round(
                    $Json.end.sum_sent.bits_per_second / 1000000, 3
                )

                $Retransmissoes = $Json.end.sum_sent.retransmits

                $TempoIperf = $Json.end.sum_received.seconds

                if (
                    $null -eq $ThroughputRecebido -or
                    $null -eq $ThroughputEnviado -or
                    $null -eq $TempoIperf
                ) {
                    throw "Metricas incompletas no resultado do iperf3."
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

            # ------------------------------------------------
            # REGISTRAR RESULTADO
            # ------------------------------------------------

            $Dados = @{

                DataHora = $Inicio.ToString("s")

                Backend = $Backend

                Repeticao = $RepeticaoAtual

                Tentativa = $Tentativa

                DuracaoConfiguradaSegundos = $Duracao

                TempoIperfSegundos = $TempoIperf

                TempoParedeSegundos = [math]::Round(
                    $Cronometro.Elapsed.TotalSeconds, 3
                )

                ThroughputRecebidoMbps = $ThroughputRecebido

                ThroughputEnviadoMbps = $ThroughputEnviado

                Retransmissoes = $Retransmissoes

                ExitCode = if ($Sucesso) { 0 } else { -1 }

                Sucesso = $Sucesso

                Erro = $Erro
            }

            Adicionar-Resultado "rede.csv" $Dados

            # ------------------------------------------------
            # EXIBIR RESULTADOS
            # ------------------------------------------------

            if ($Sucesso) {

                $Repeticao++

                Write-Host "Repeticao concluida com sucesso."
                Write-Host "Throughput recebido: $ThroughputRecebido Mbps"
                Write-Host "Throughput enviado: $ThroughputEnviado Mbps"
                Write-Host "Retransmissoes: $Retransmissoes"

            }
            else {

                Write-Warning "Repeticao invalida. Consulte o CSV."

            }

        }

        if (-not $Concluida) {

            throw "Nao foi possivel concluir a repeticao $RepeticaoAtual apos $MaxTentativas tentativas."

        }
    }

}
finally {

    # ========================================================
    # 6. LIMPEZA
    # ========================================================

    Write-Host ""
    Write-Host "Removendo recursos temporarios..."

    & docker rm -f $Servidor *> $null

    & docker network rm $Rede *> $null

    Write-Host "Limpeza concluida."

}

# ============================================================
# 7. FINALIZACAO
# ============================================================

Write-Host ""
Write-Host "=========================================="
Write-Host " TESTE DE REDE CONCLUIDO"
Write-Host " Backend: $Backend"
Write-Host " Repeticoes validas: $Repeticao"
Write-Host " Resultado: $PastaResultados\rede.csv"
Write-Host "=========================================="
