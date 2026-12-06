
import pandas as pd
import matplotlib.pyplot as plt
import os

# Pasta dos resultados
pasta = r"C:\Users\Marizoca\Desktop\resultados\analise-docker"

arquivos = {
    "Docker VMM": os.path.join(pasta, "rede_docker_vmm.csv"),
    "WSL2": os.path.join(pasta, "rede_wsl2.csv")
}

metricas = {
    "ThroughputEnviadoMbps": "Vazão enviada (Mbps)",
    "ThroughputRecebidoMbps": "Vazão recebida (Mbps)",
    "Retransmissoes": "Retransmissões",
    "TempoParedeSegundos": "Tempo total (segundos)"
}

resultados = {}

# Ler e tratar os arquivos
for backend, caminho in arquivos.items():

    if not os.path.exists(caminho):
        print(f"\nERRO: Arquivo não encontrado: {caminho}")
        continue

    df = pd.read_csv(caminho, encoding="utf-8-sig")

    # Limpar nomes das colunas
    df.columns = [
        str(col).replace("\ufeff", "").strip().strip('"')
        for col in df.columns
    ]

    # Filtrar execuções bem-sucedidas
    df["Sucesso"] = (
        df["Sucesso"].astype(str).str.strip().str.lower()
    )

    df = df[df["Sucesso"].isin(["true", "1", "sim"])].copy()

    # Converter valores numéricos com vírgula decimal
    for coluna in metricas:
        df[coluna] = pd.to_numeric(
            df[coluna].astype(str).str.replace(",", ".", regex=False),
            errors="coerce"
        )

    resultados[backend] = df

# Exibir estatísticas
print("\n" + "=" * 60)
print("ANÁLISE DE DESEMPENHO DA REDE")
print("=" * 60)

for backend, df in resultados.items():

    print(f"\nBACKEND: {backend}")
    print("-" * 60)

    print(f"Repetições válidas: {len(df)}")

    for coluna, descricao in metricas.items():

        valores = df[coluna].dropna()

        if valores.empty:
            print(f"\n{descricao}: nenhum dado válido.")
            continue

        print(f"\n{descricao}")
        print(f"Média: {valores.mean():.2f}")
        print(f"Mediana: {valores.median():.2f}")
        print(f"Desvio-padrão: {valores.std():.2f}")
        print(f"Mínimo: {valores.min():.2f}")
        print(f"Máximo: {valores.max():.2f}")

# Gerar gráficos comparativos
for coluna, descricao in metricas.items():

    nomes = []
    medias = []
    desvios = []

    for backend in ["Docker VMM", "WSL2"]:

        if backend not in resultados:
            continue

        valores = resultados[backend][coluna].dropna()

        if valores.empty:
            continue

        nomes.append(backend)
        medias.append(valores.mean())
        desvios.append(valores.std())

    if not nomes:
        continue

    plt.figure(figsize=(8, 5))

    plt.bar(
        nomes,
        medias,
        yerr=desvios,
        capsize=6,
        width=0.5
    )

    plt.title(f"Comparação de rede - {descricao}")
    plt.ylabel(descricao)
    plt.xlabel("Backend")
    plt.grid(axis="y", linestyle="--", alpha=0.4)

    plt.tight_layout()

    nome_arquivo = f"comparacao_rede_{coluna}.png"

    plt.savefig(
        os.path.join(pasta, nome_arquivo),
        dpi=300
    )

    plt.show()

print("\nAnálise de rede concluída!")
