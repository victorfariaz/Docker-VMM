
import pandas as pd
import matplotlib.pyplot as plt
import os

# Pasta dos resultados
pasta = r"C:\Users\Marizoca\Desktop\resultados\analise-docker"

arquivos = {
    "Docker VMM": os.path.join(pasta, "inicializacao_docker_vmm.csv"),
    "WSL2": os.path.join(pasta, "inicializacao_wsl2.csv")
}

resultados = {}

# Ler os arquivos
for backend, caminho in arquivos.items():

    if not os.path.exists(caminho):
        print(f"\nERRO: Arquivo não encontrado: {caminho}")
        continue

    df = pd.read_csv(caminho, encoding="utf-8-sig")

    df.columns = [
        str(col).replace("\ufeff", "").strip().strip('"')
        for col in df.columns
    ]

    # Filtrar execuções bem-sucedidas
    df["Sucesso"] = (
        df["Sucesso"].astype(str).str.strip().str.lower()
    )

    df["Estado"] = (
        df["Estado"].astype(str).str.strip().str.lower()
    )

    df = df[
        df["Sucesso"].isin(["true", "1", "sim"])
        & df["Estado"].isin(["true", "1", "sim"])
    ].copy()

    # Converter tempo para número
    df["TempoInicializacaoSegundos"] = pd.to_numeric(
        df["TempoInicializacaoSegundos"]
        .astype(str)
        .str.replace(",", ".", regex=False),
        errors="coerce"
    )

    df = df.dropna(subset=["TempoInicializacaoSegundos"])

    resultados[backend] = df

# Exibir estatísticas
print("\n" + "=" * 60)
print("ANÁLISE DO TEMPO DE INICIALIZAÇÃO")
print("=" * 60)

for backend, df in resultados.items():

    valores = df["TempoInicializacaoSegundos"]

    print(f"\nBACKEND: {backend}")
    print("-" * 60)

    print(f"Repetições válidas: {len(valores)}")
    print(f"Média: {valores.mean():.4f} segundos")
    print(f"Mediana: {valores.median():.4f} segundos")
    print(f"Desvio-padrão: {valores.std():.4f} segundos")
    print(f"Mínimo: {valores.min():.4f} segundos")
    print(f"Máximo: {valores.max():.4f} segundos")

    print("\nLimites de CPU encontrados:")
    print(df["LimiteCPU"].value_counts().to_string())

    print("\nLimites de memória encontrados:")
    print(df["LimiteMemoria"].value_counts().to_string())

# Gerar gráfico comparativo
nomes = []
medias = []
desvios = []

for backend in ["Docker VMM", "WSL2"]:

    if backend not in resultados:
        continue

    valores = resultados[backend]["TempoInicializacaoSegundos"]

    if valores.empty:
        continue

    nomes.append(backend)
    medias.append(valores.mean())
    desvios.append(valores.std())

if nomes:

    plt.figure(figsize=(8, 5))

    plt.bar(
        nomes,
        medias,
        yerr=desvios,
        capsize=6,
        width=0.5
    )

    plt.title("Comparação do tempo de inicialização dos containers")
    plt.ylabel("Tempo (segundos)")
    plt.xlabel("Backend")
    plt.grid(axis="y", linestyle="--", alpha=0.4)

    plt.tight_layout()

    plt.savefig(
        os.path.join(pasta, "comparacao_inicializacao.png"),
        dpi=300
    )

    plt.show()

print("\nAnálise de inicialização concluída!")
