
import pandas as pd
import matplotlib.pyplot as plt
from pathlib import Path

# ==========================================
# CAMINHOS DOS ARQUIVOS
# ==========================================

PASTA = Path(r"C:\Users\Marizoca\Desktop\resultados\analise-docker")

ARQUIVOS = {
    "WSL2": PASTA / "memoria_wsl2.csv",
    "Docker VMM": PASTA / "memoria_docker_vmm.csv"
}

# ==========================================
# LEITURA DOS CSVs
# ==========================================

dados = []

for backend, arquivo in ARQUIVOS.items():

    if not arquivo.exists():
        raise FileNotFoundError(f"Arquivo não encontrado: {arquivo}")

    df = pd.read_csv(arquivo, encoding="utf-8-sig")

    df.columns = df.columns.str.strip()

    # Mantém apenas execuções bem-sucedidas
    df["Sucesso"] = (
        df["Sucesso"]
        .astype(str)
        .str.strip()
        .str.lower()
    )

    df = df[df["Sucesso"].isin(["true", "1", "sim"])].copy()

    # Converte a taxa de transferência para número
    df["TaxaMiBPorSegundo"] = pd.to_numeric(
        df["TaxaMiBPorSegundo"]
        .astype(str)
        .str.replace(",", ".", regex=False),
        errors="coerce"
    )

    df["Operacao"] = (
        df["Operacao"]
        .astype(str)
        .str.strip()
        .str.lower()
    )

    df["Backend"] = backend

    df = df.dropna(subset=["TaxaMiBPorSegundo"])

    dados.append(df)

dados = pd.concat(dados, ignore_index=True)

# ==========================================
# ESTATÍSTICAS
# ==========================================

metricas = [
    "Média",
    "Mediana",
    "Desvio padrão",
    "Mínimo",
    "Máximo"
]

def calcular_estatisticas(valores):
    return [
        valores.mean(),
        valores.median(),
        valores.std(),
        valores.min(),
        valores.max()
    ]

for operacao in ["leitura", "escrita"]:

    grupo = dados[dados["Operacao"] == operacao]

    if grupo.empty:
        print(f"\nNenhum resultado válido para {operacao}.")
        continue

    print("\n" + "=" * 55)
    print(f"ANÁLISE DE MEMÓRIA - {operacao.upper()}")
    print("=" * 55)

    for backend in ["WSL2", "Docker VMM"]:

        valores = grupo[
            grupo["Backend"] == backend
        ]["TaxaMiBPorSegundo"]

        if valores.empty:
            print(f"\n{backend}: nenhum resultado válido.")
            continue

        estatisticas = calcular_estatisticas(valores)

        print(f"\n{backend} - {len(valores)} execuções válidas")

        for nome, valor in zip(metricas, estatisticas):
            print(f"{nome}: {valor:.2f} MiB/s")

    # ======================================
    # GRÁFICO COMPARATIVO
    # ======================================

    resumo = grupo.groupby("Backend")[
        "TaxaMiBPorSegundo"
    ].mean()

    ordem = ["WSL2", "Docker VMM"]
    resumo = resumo.reindex(ordem).dropna()

    plt.figure(figsize=(8, 5))

    resumo.plot(
        kind="bar",
        rot=0
    )

    plt.title(f"Desempenho de memória - {operacao.capitalize()}")
    plt.xlabel("Backend")
    plt.ylabel("Taxa de transferência (MiB/s)")
    plt.grid(axis="y", linestyle="--", alpha=0.5)

    plt.tight_layout()

    nome_arquivo = f"comparacao_memoria_{operacao}.png"

    plt.savefig(PASTA / nome_arquivo, dpi=300)

    plt.close()

    print(f"\nGráfico salvo: {nome_arquivo}")

print("\nAnálise de memória concluída.")
