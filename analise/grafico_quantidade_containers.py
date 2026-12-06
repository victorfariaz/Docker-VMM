
import pandas as pd
import matplotlib.pyplot as plt
import os

pasta = r"C:\Users\Marizoca\Desktop\resultados\analise-docker"

arquivos = {
    "Docker VMM": os.path.join(
        pasta, "quantidade_containers_docker_vmm.csv"
    ),
    "WSL2": os.path.join(
        pasta, "quantidade_containers_wsl2.csv"
    )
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

    df["TempoInicializacaoSegundos"] = pd.to_numeric(
        df["TempoInicializacaoSegundos"]
        .astype(str).str.replace(",", ".", regex=False),
        errors="coerce"
    )

    df["QuantidadeSolicitada"] = pd.to_numeric(
        df["QuantidadeSolicitada"],
        errors="coerce"
    )

    df["ContainersAtivosConfirmados"] = pd.to_numeric(
        df["ContainersAtivosConfirmados"],
        errors="coerce"
    )

    # Considerar apenas testes bem-sucedidos
    # em que todos os containers solicitados foram confirmados
    df = df[
        (df["Sucesso"].isin(["true", "1", "sim"]))
        & (
            df["ContainersAtivosConfirmados"]
            == df["QuantidadeSolicitada"]
        )
    ].copy()

    df = df.dropna(
        subset=[
            "TempoInicializacaoSegundos",
            "QuantidadeSolicitada"
        ]
    )

    resultados[backend] = df

# Estatísticas
print("\n" + "=" * 65)
print("ANÁLISE DA QUANTIDADE DE CONTAINERS")
print("=" * 65)

for backend, df in resultados.items():

    print(f"\nBACKEND: {backend}")
    print("-" * 65)

    for quantidade in [1, 2, 4, 8]:

        dados = df[
            df["QuantidadeSolicitada"] == quantidade
        ]

        valores = dados["TempoInicializacaoSegundos"].dropna()

        if valores.empty:
            print(f"\n{quantidade} containers: nenhum resultado válido.")
            continue

        print(f"\nQUANTIDADE: {quantidade} containers")
        print(f"Repetições válidas: {len(valores)}")
        print(f"Média: {valores.mean():.4f} segundos")
        print(f"Mediana: {valores.median():.4f} segundos")
        print(f"Desvio-padrão: {valores.std():.4f} segundos")
        print(f"Mínimo: {valores.min():.4f} segundos")
        print(f"Máximo: {valores.max():.4f} segundos")

# Gráfico comparativo
quantidades = [1, 2, 4, 8]
backends = ["Docker VMM", "WSL2"]

medias = {}
desvios = {}

for backend in backends:

    medias[backend] = []
    desvios[backend] = []

    for quantidade in quantidades:

        if backend not in resultados:
            medias[backend].append(float("nan"))
            desvios[backend].append(0)
            continue

        dados = resultados[backend]

        valores = dados.loc[
            dados["QuantidadeSolicitada"] == quantidade,
            "TempoInicializacaoSegundos"
        ].dropna()

        medias[backend].append(
            valores.mean() if not valores.empty else float("nan")
        )

        desvios[backend].append(
            valores.std() if len(valores) > 1 else 0
        )

# Desenhar barras lado a lado
posicoes = range(len(quantidades))
largura = 0.35

plt.figure(figsize=(9, 5))

for i, backend in enumerate(backends):

    deslocamento = (i - 0.5) * largura

    plt.bar(
        [p + deslocamento for p in posicoes],
        medias[backend],
        width=largura,
        yerr=desvios[backend],
        capsize=5,
        label=backend
    )

plt.xticks(list(posicoes), quantidades)
plt.xlabel("Quantidade de containers")
plt.ylabel("Tempo de inicialização (segundos)")
plt.title("Tempo de inicialização por quantidade de containers")
plt.legend()
plt.grid(axis="y", linestyle="--", alpha=0.4)

plt.tight_layout()

plt.savefig(
    os.path.join(pasta, "comparacao_quantidade_containers.png"),
    dpi=300
)

plt.show()

print("\nAnálise de quantidade de containers concluída!")
