
# ============================================================
# cpu.ps1
# Teste de desempenho de CPU: Docker VMM x WSL2
# ============================================================

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "00-config.ps1")

Write-Host ""
Write-Host "============================================"
Write-Host " TESTE DE CPU"
Write-Host " Backend: $Backend"
Write-Host " Repeticoes: $Repeticoes"
Write-Host "============================================"
Write-Host ""

for ($i = 1; $i -le $Repeticoes; $i++) {

    $nome = "bench-cpu-$PID-$i"

    $inicio = Get-Date
    $cronometro = [System.Diagnostics.Stopwatch]::StartNew()

    $events = $null
    $total = $null
    $totalEventos = $null
    $latenciaMedia = $null
    $latenciaP95 = $null

    $exitCode = -1
    $log = ""
    $erro = ""

    try {

        # 1. EXECUTAR O TESTE DE CPU

        $r = Executar-Container `
            -Nome $nome `
            -Comando "sysbench cpu --cpu-max-prime=20000 --threads=1 --time=10 run"

        $exitCode = $r.ExitCode
        $log = $r.Output

        # 2. VERIFICAR SE A EXECUCAO FOI BEM-SUCEDIDA

        if ($exitCode -ne 0) {
            throw "Container terminou com codigo de saida $exitCode."
        }

        # 3. EXTRAIR AS METRICAS DO SYSBENCH

        $events = Obter-Numero `
            -Texto $log `
            -Padrao '(?m)^\s*events per second:\s*([0-9.,]+)'

        $total = Obter-Numero `
            -Texto $log `
            -Padrao '(?m)^\s*total time:\s*([0-9.,]+)s'

        $totalEventos = Obter-Numero `
            -Texto $log `
            -Padrao '(?m)^\s*total number of events:\s*([0-9.,]+)'

        $latenciaMedia = Obter-Numero `
            -Texto $log `
            -Padrao '(?m)^\s*avg:\s*([0-9.,]+)'

        $latenciaP95 = Obter-Numero `
            -Texto $log `
            -Padrao '(?m)^\s*95th percentile:\s*([0-9.,]+)'

        # 4. VALIDAR SE AS METRICAS FORAM EXTRAIDAS

        if (
            $null -eq $events -or
            $null -eq $total -or
            $null -eq $totalEventos -or
            $null -eq $latenciaMedia -or
            $null -eq $latenciaP95
        ) {
            throw "Nao foi possivel extrair todas as metricas do Sysbench."
        }

    }
    catch {

        $erro = $_.Exception.Message

        Write-Host "ERRO na repeticao $i : $erro" -ForegroundColor Red

    }
    finally {

        $cronometro.Stop()

    }

    # 5. CALCULAR O TEMPO TOTAL DA EXECUCAO

    $seg = $cronometro.Elapsed.TotalSeconds

    # 6. VERIFICAR O RESULTADO DA REPETICAO

    $sucesso = (
        $exitCode -eq 0 -and
        $null -ne $events -and
        $null -ne $total -and
        $null -ne $totalEventos -and
        $null -ne $latenciaMedia -and
        $null -ne $latenciaP95
    )

    # 7. SALVAR RESULTADOS NO CSV

    Adicionar-Resultado "cpu.csv" @{

        DataHora = $inicio.ToString("s")

        Backend = $Backend

        Repeticao = $i

        Threads = 1

        PrimeMax = 20000

        DuracaoConfiguradaSegundos = 10

        TempoParedeSegundos = [math]::Round($seg, 3)

        EventosPorSegundo = $events

        TotalEventos = $totalEventos

        TempoTotalSysbench = $total

        LatenciaMediaMs = $latenciaMedia

        LatenciaP95Ms = $latenciaP95

        ExitCode = $exitCode

        Sucesso = $sucesso

        Erro = $erro

        Log = $log
    }

    # 8. MOSTRAR RESULTADO

    if ($sucesso) {

        Write-Host "CPU repeticao $i/$Repeticoes concluida."
        Write-Host "Eventos por segundo: $events"
        Write-Host "Latencia media: $latenciaMedia ms"
        Write-Host "Latencia P95: $latenciaP95 ms"

    }
    else {

        Write-Warning "Repeticao $i/$Repeticoes invalida. Consulte o CSV."

    }

    Write-Host "--------------------------------------------"
}

Write-Host ""
Write-Host "============================================"
Write-Host " TESTE DE CPU CONCLUIDO"
Write-Host " Resultado: resultados\cpu.csv"
Write-Host "============================================"
