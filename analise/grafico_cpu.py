
import pandas as pd
import matplotlib.pyplot as plt
from pathlib import Path

# ==========================================
# CAMINHOS DOS ARQUIVOS
# ==========================================

PASTA = Path(
    r"C:\Users\Marizoca\Desktop\resultados\analise-docker"
)

ARQUIVOS = {
    "WSL2": PASTA / "cpu_wsl2.csv",
    "Docker VMM": PASTA / "cpu_docker_vmm.csv"
}

# ==========================================
# LEITURA E TRATAMENTO DOS CSVs
# ==========================================

dados = []

for backend, arquivo in ARQUIVOS.items():

    if not arquivo.exists():
        raise FileNotFoundError(
            f"Arquivo não encontrado: {arquivo}"
        )

    # Lê o CSV preservando os campos entre aspas
    df = pd.read_csv(
        arquivo,
        sep=",",
        encoding="utf-8-sig",
        quotechar='"',
        decimal=","
    )

    # Limpa os nomes das colunas
    df.columns = (
        df.columns
        .str.strip()
        .str.replace("\ufeff", "", regex=False)
    )

    # Confere as colunas necessárias
    colunas_necessarias = [
        "EventosPorSegundo",
        "Sucesso"
    ]

    for coluna in colunas_necessarias:
        if coluna not in df.columns:
            raise ValueError(
                f"Coluna '{coluna}' não encontrada em {arquivo.name}. "
                f"Colunas disponíveis: {list(df.columns)}"
            )

    # Mantém apenas execuções bem-sucedidas
    df["Sucesso"] = (
        df["Sucesso"]
        .astype(str)
        .str.strip()
        .str.lower()
    )

    df = df[
        df["Sucesso"].isin(["true", "1", "sim"])
    ].copy()

    # Converte eventos por segundo em número
    df["EventosPorSegundo"] = pd.to_numeric(
        df["EventosPorSegundo"],
        errors="coerce"
    )

    # Remove registros sem valor válido
    df = df.dropna(
        subset=["EventosPorSegundo"]
    )

    # Identifica o backend
    df["Backend"] = backend

    print(
        f"{backend}: {len(df)} execuções válidas encontradas."
    )

    dados.append(df)

# Junta os resultados dos dois backends
dados = pd.concat(
    dados,
    ignore_index=True
)

# ==========================================
# ESTATÍSTICAS DESCRITIVAS
# ==========================================

print("\n" + "=" * 60)
print("ANÁLISE DE DESEMPENHO DA CPU")
print("=" * 60)

for backend in ["WSL2", "Docker VMM"]:

    valores = dados.loc[
        dados["Backend"] == backend,
        "EventosPorSegundo"
    ]

    if valores.empty:
        print(f"\n{backend}: nenhum resultado válido.")
        continue

    print(
        f"\n{backend} - {len(valores)} execuções válidas"
    )

    print(
        f"Média: {valores.mean():.2f} eventos/s"
    )

    print(
        f"Mediana: {valores.median():.2f} eventos/s"
    )

    print(
        f"Desvio padrão: {valores.std():.2f} eventos/s"
    )

    print(
        f"Mínimo: {valores.min():.2f} eventos/s"
    )

    print(
        f"Máximo: {valores.max():.2f} eventos/s"
    )

# ==========================================
# COMPARAÇÃO DO NÚMERO DE REPETIÇÕES
# ==========================================

print("\n" + "=" * 60)
print("CONFERÊNCIA DAS REPETIÇÕES")
print("=" * 60)

for backend in ["WSL2", "Docker VMM"]:

    quantidade = len(
        dados[dados["Backend"] == backend]
    )

    print(
        f"{backend}: {quantidade} execuções válidas"
    )

    if quantidade != 30:
        print(
            "ATENÇÃO: quantidade diferente das 30 repetições planejadas."
        )

# ==========================================
# GRÁFICO COMPARATIVO
# ==========================================

resumo = (
    dados.groupby("Backend")["EventosPorSegundo"]
    .mean()
    .reindex(["WSL2", "Docker VMM"])
    .dropna()
)

plt.figure(figsize=(8, 5))

resumo.plot(
    kind="bar",
    rot=0
)

plt.title(
    "Comparação do desempenho de CPU"
)

plt.xlabel(
    "Backend"
)

plt.ylabel(
    "Eventos por segundo (Eventos/s)"
)

plt.grid(
    axis="y",
    linestyle="--",
    alpha=0.5
)

plt.tight_layout()

# Salva o gráfico
arquivo_grafico = (
    PASTA / "comparacao_cpu.png"
)

plt.savefig(
    arquivo_grafico,
    dpi=300,
    bbox_inches="tight"
)

plt.close()

print("\n" + "=" * 60)
print("RESULTADO")
print("=" * 60)

print(
    f"Gráfico salvo em: {arquivo_grafico}"
)

print(
    "\nAnálise de CPU concluída."
)
