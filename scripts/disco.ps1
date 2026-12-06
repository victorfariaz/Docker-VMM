
# ============================================================
# disco.ps1
# Teste de desempenho de armazenamento: Docker VMM x WSL2
# Ferramenta: Sysbench File I/O
# ============================================================

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "00-config.ps1")

# ============================================================
# 1. CONFIGURACOES DO TESTE
# ============================================================

$TamanhoArquivo = "1G"
$TamanhoArquivoMiB = 1024
$Bloco = "4K"
$Duracao = 10
$Threads = 1

$Volume = "sysbench-bench-$PID"

$ArquivoCSV = Join-Path $PastaResultados "disco.csv"

Write-Host ""
Write-Host "============================================"
Write-Host " TESTE DE DISCO - SYSBENCH FILE I/O"
Write-Host " Backend: $Backend"
Write-Host " Arquivo: $TamanhoArquivo"
Write-Host " Bloco: $Bloco"
Write-Host " Duracao: $Duracao segundos"
Write-Host " Threads: $Threads"
Write-Host " Repeticoes: $Repeticoes"
Write-Host "============================================"
Write-Host ""

# ============================================================
# 2. FUNCAO PARA EXECUTAR O SYSBENCH
# ============================================================

function Executar-Sysbench {

    param(
        [string[]]$Argumentos
    )

    $ArgumentosDocker = @(
        "run",
        "--rm",
        "--cpus=$LimiteCPU",
        "--memory=$LimiteMemoria",
        "--mount",
        "type=volume,source=$Volume,target=/bench",
        "--workdir",
        "/bench",
        $Imagem,
        "sysbench",
        "fileio"
    ) + $Argumentos

    $Saida = & docker @ArgumentosDocker 2>&1

    $Codigo = $LASTEXITCODE

    return [PSCustomObject]@{
        Saida = ($Saida | Out-String).Trim()
        Codigo = $Codigo
    }
}

# ============================================================
# 3. CRIAR VOLUME DOCKER
# ============================================================

try {

    & docker volume create $Volume | Out-Null

    if ($LASTEXITCODE -ne 0) {
        throw "Erro ao criar o volume Docker."
    }

    Write-Host "Volume Docker criado: $Volume"

    # ========================================================
    # 4. PREPARAR ARQUIVO DE TESTE
    # ========================================================

    Write-Host ""
    Write-Host "Preparando arquivo de teste..."

    $Preparacao = Executar-Sysbench -Argumentos @(
        "--file-total-size=$TamanhoArquivo",
        "--file-block-size=$Bloco",
        "--file-num=1",
        "--file-test-mode=seqwr",
        "--file-extra-flags=direct",
        "prepare"
    )

    if ($Preparacao.Codigo -ne 0) {
        throw "Erro na preparacao: $($Preparacao.Saida)"
    }

    Write-Host "Arquivo preparado com sucesso."

    # ========================================================
    # 5. EXECUTAR TESTES DE LEITURA E ESCRITA
    # ========================================================

    foreach ($Tipo in @("write", "read")) {

        if ($Tipo -eq "write") {
            $Modo = "seqrewr"
        }
        else {
            $Modo = "seqrd"
        }

        Write-Host ""
        Write-Host "Iniciando teste: $Tipo"

        for ($Rep = 1; $Rep -le $Repeticoes; $Rep++) {

            $Cronometro = [System.Diagnostics.Stopwatch]::StartNew()

            $Execucao = $null

            $TempoSysbench = $null
            $IOPS = $null
            $Vazao = $null
            $Latencia = $null
            $LatenciaP95 = $null

            $Erro = ""
            $Sucesso = $false

            try {

                # ------------------------------------------------
                # EXECUTAR BENCHMARK
                # ------------------------------------------------

                $Execucao = Executar-Sysbench -Argumentos @(
                    "--file-total-size=$TamanhoArquivo",
                    "--file-block-size=$Bloco",
                    "--file-num=1",
                    "--file-test-mode=$Modo",
                    "--file-extra-flags=direct",
                    "--time=$Duracao",
                    "--threads=$Threads",
                    "run"
                )

                if ($Execucao.Codigo -ne 0) {
                    throw "Erro na execucao do Sysbench: $($Execucao.Saida)"
                }

                $Texto = $Execucao.Saida

                # ------------------------------------------------
                # EXTRAIR TEMPO DO SYSBENCH
                # ------------------------------------------------

                $TempoSysbench = Obter-Numero `
                    -Texto $Texto `
                    -Padrao '(?m)^\s*total time:\s*([0-9.,]+)s'

                # ------------------------------------------------
                # EXTRAIR IOPS E VAZAO
                # ------------------------------------------------

                if ($Tipo -eq "write") {

                    $IOPS = Obter-Numero `
                        -Texto $Texto `
                        -Padrao '(?m)^\s*writes/s:\s*([0-9.,]+)'

                    $Vazao = Obter-Numero `
                        -Texto $Texto `
                        -Padrao '(?m)^\s*written,\s*MiB/s:\s*([0-9.,]+)'

                }
                else {

                    $IOPS = Obter-Numero `
                        -Texto $Texto `
                        -Padrao '(?m)^\s*reads/s:\s*([0-9.,]+)'

                    $Vazao = Obter-Numero `
                        -Texto $Texto `
                        -Padrao '(?m)^\s*read,\s*MiB/s:\s*([0-9.,]+)'
                }

                # ------------------------------------------------
                # EXTRAIR LATENCIAS
                # ------------------------------------------------

                $Latencia = Obter-Numero `
                    -Texto $Texto `
                    -Padrao '(?m)^\s*avg:\s*([0-9.,]+)'

                $LatenciaP95 = Obter-Numero `
                    -Texto $Texto `
                    -Padrao '(?m)^\s*95th percentile:\s*([0-9.,]+)'

                # ------------------------------------------------
                # VALIDAR METRICAS
                # ------------------------------------------------

                if (
                    $null -eq $TempoSysbench -or
                    $null -eq $IOPS -or
                    $null -eq $Vazao -or
                    $null -eq $Latencia -or
                    $null -eq $LatenciaP95
                ) {
                    throw "Nao foi possivel extrair todas as metricas: $Texto"
                }

                $Sucesso = $true

            }
            catch {

                $Erro = $_.Exception.Message

                Write-Host "ERRO na repeticao $Rep : $Erro" -ForegroundColor Red

            }
            finally {

                $Cronometro.Stop()

            }

            # ====================================================
            # 6. SALVAR RESULTADO DE CADA REPETICAO
            # ====================================================

            $Dados = @{

                DataHora = (Get-Date).ToString("s")

                Backend = $Backend

                Tipo = $Tipo

                Modo = $Modo

                Repeticao = $Rep

                TamanhoArquivoMiB = $TamanhoArquivoMiB

                Bloco = $Bloco

                Threads = $Threads

                DuracaoConfiguradaSegundos = $Duracao

                TempoSysbenchSegundos = $TempoSysbench

                TempoParedeSegundos = [math]::Round(
                    $Cronometro.Elapsed.TotalSeconds, 3
                )

                IOPS = $IOPS

                VazaoMiBPorSegundo = $Vazao

                LatenciaMediaMs = $Latencia

                LatenciaP95Ms = $LatenciaP95

                ExitCode = if ($null -ne $Execucao) {
                    $Execucao.Codigo
                } else {
                    -1
                }

                Sucesso = $Sucesso

                Erro = $Erro
            }

            Adicionar-Resultado "disco.csv" $Dados

            # ====================================================
            # 7. MOSTRAR RESULTADO
            # ====================================================

            if ($Sucesso) {

                Write-Host "Teste $Tipo | Repeticao $Rep/$Repeticoes concluida."
                Write-Host "IOPS: $IOPS"
                Write-Host "Vazao: $Vazao MiB/s"
                Write-Host "Latencia media: $Latencia ms"
                Write-Host "Latencia P95: $LatenciaP95 ms"

            }
            else {

                Write-Warning "Repeticao $Rep/$Repeticoes invalida. Consulte o CSV."

            }

            Write-Host "--------------------------------------------"
        }
    }
}
catch {

    Write-Host ""
    Write-Host "ERRO GERAL: $($_.Exception.Message)" -ForegroundColor Red

    throw

}
finally {

    # ========================================================
    # 8. REMOVER VOLUME DOCKER
    # ========================================================

    & docker volume rm -f $Volume *> $null

    Write-Host ""
    Write-Host "Volume temporario removido."

}

# ============================================================
# 9. FINALIZACAO
# ============================================================

Write-Host ""
Write-Host "============================================"
Write-Host " TESTE DE DISCO CONCLUIDO"
Write-Host " Resultado: $ArquivoCSV"
Write-Host "============================================"
