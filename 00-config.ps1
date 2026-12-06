
# ============================================================
# 00-config.ps1
# Configuracao comum dos experimentos Docker VMM x WSL2
# ============================================================


# 1. CONFIGURACOES DOS EXPERIMENTOS

$Backend = "Docker VMM"
$Repeticoes = 30

$Imagem = "docker-vmm-bench:1.0"

$LimiteCPU = "2"
$LimiteMemoria = "2g"


# 2. DIRETORIOS DO PROJETO

$RaizProjeto = Split-Path -Parent $PSScriptRoot

$PastaResultados = Join-Path $RaizProjeto "resultados"

New-Item -ItemType Directory -Force -Path $PastaResultados | Out-Null


# 3. VERIFICACAO DO AMBIENTE DOCKER

function Testar-Docker {

    $cmd = Get-Command docker.exe -ErrorAction SilentlyContinue

    if (-not $cmd) {
        throw "Docker CLI nao encontrado. Abra o Docker Desktop."
    }

    & cmd.exe /c "docker info >nul 2>nul"

    if ($LASTEXITCODE -ne 0) {
        throw "Docker Engine nao respondeu. Abra o Docker Desktop."
    }

    & cmd.exe /c "docker image inspect $Imagem >nul 2>nul"

    if ($LASTEXITCODE -ne 0) {
        throw "Imagem '$Imagem' nao encontrada. Construa a imagem antes dos testes."
    }

    Write-Host "Docker Engine OK."
    Write-Host "Imagem $Imagem encontrada."
    Write-Host "Backend informado: $Backend"
    Write-Host "Repeticoes por condicao: $Repeticoes"
}


# 4. FUNCAO PARA SALVAR RESULTADOS EM CSV

function Adicionar-Resultado {

    param(
        [string]$Arquivo,
        [hashtable]$Dados
    )

    $caminho = Join-Path $PastaResultados $Arquivo

    $obj = [pscustomobject]$Dados

    if (Test-Path $caminho) {

        $obj | Export-Csv -Path $caminho -NoTypeInformation -Append -Encoding UTF8

    } else {

        $obj | Export-Csv -Path $caminho -NoTypeInformation -Encoding UTF8

    }
}


# 5. FUNCAO PARA EXECUTAR CONTAINERS

function Executar-Container {

    param(
        [string]$Nome,
        [string]$Comando,
        [string[]]$ArgumentosExtras = @()
    )

    $argsDocker = @(
        "run",
        "--rm",
        "--name", $Nome,
        "--cpus=$LimiteCPU",
        "--memory=$LimiteMemoria"
    ) + $ArgumentosExtras + @(
        $Imagem,
        "bash",
        "-lc",
        $Comando
    )

    $saida = & docker @argsDocker 2>&1

    $codigo = $LASTEXITCODE

    return [pscustomobject]@{
        ExitCode = $codigo
        Output = ($saida | Out-String).Trim()
    }
}


# 6. FUNCAO PARA EXTRAIR NUMEROS DOS RESULTADOS

function Obter-Numero {

    param(
        [string]$Texto,
        [string]$Padrao
    )

    $m = [regex]::Match($Texto, $Padrao)

    if ($m.Success) {

        $s = $m.Groups[1].Value.Replace(",", ".")

        $n = 0.0

        if ([double]::TryParse(
            $s,
            [Globalization.NumberStyles]::Any,
            [Globalization.CultureInfo]::InvariantCulture,
            [ref]$n
        )) {
            return $n
        }
    }

    return $null
}


# 7. EXECUCAO DA VERIFICACAO INICIAL

try {

    Testar-Docker

} catch {

    Write-Host "ERRO: $($_.Exception.Message)" -ForegroundColor Red

    throw
}
