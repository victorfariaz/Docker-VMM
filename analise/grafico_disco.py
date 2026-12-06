
import pandas as pd
import matplotlib.pyplot as plt
import os

# Pasta dos resultados
pasta = r"C:\Users\Marizoca\Desktop\resultados\analise-docker"

arquivos = {
    "Docker VMM": os.path.join(pasta, "disco_docker_vmm.csv"),
    "WSL2": os.path.join(pasta, "disco_wsl2.csv")
}

metricas = {
    "VazaoMiBPorSegundo": "Vazão (MiB/s)",
    "IOPS": "Operações por segundo (IOPS)",
    "LatenciaMediaMs": "Latência média (ms)",
    "LatenciaP95Ms": "Latência P95 (ms)"
}

resultados = {}

# Leitura e tratamento dos CSVs
for backend, caminho in arquivos.items():

    if not os.path.exists(caminho):
        print(f"\nERRO: Arquivo não encontrado: {caminho}")
        continue

    df = pd.read_csv(caminho, encoding="utf-8-sig")

    df.columns = [
        str(col).replace("\ufeff", "").strip().strip('"')
        for col in df.columns
    ]

    # Filtrar somente execuções bem-sucedidas
    df["Sucesso"] = (
        df["Sucesso"].astype(str).str.strip().str.lower()
    )

    df = df[df["Sucesso"].isin(["true", "1", "sim"])].copy()

    # Converter números com vírgula decimal
    for coluna in metricas:
        df[coluna] = pd.to_numeric(
            df[coluna].astype(str).str.replace(",", ".", regex=False),
            errors="coerce"
        )

    df["Tipo"] = df["Tipo"].astype(str).str.strip().str.lower()

    resultados[backend] = df

# Estatísticas
print("\n" + "=" * 60)
print("ANÁLISE DE DESEMPENHO DO DISCO")
print("=" * 60)

for backend, df in resultados.items():

    print(f"\nBACKEND: {backend}")
    print("-" * 60)

    for tipo in ["read", "write"]:

        dados = df[df["Tipo"] == tipo]

        if dados.empty:
            print(f"\n{tipo.upper()}: nenhum resultado válido.")
            continue

        print(f"\nOPERAÇÃO: {tipo.upper()}")
        print(f"Repetições válidas: {len(dados)}")

        for coluna, descricao in metricas.items():

            valores = dados[coluna].dropna()

            if valores.empty:
                continue

            print(f"\n{descricao}")
            print(f"Média: {valores.mean():.2f}")
            print(f"Mediana: {valores.median():.2f}")
            print(f"Desvio-padrão: {valores.std():.2f}")
            print(f"Mínimo: {valores.min():.2f}")
            print(f"Máximo: {valores.max():.2f}")

# Gerar gráficos comparativos
for tipo in ["read", "write"]:

    for coluna, descricao in metricas.items():

        nomes = []
        medias = []
        desvios = []

        for backend in ["Docker VMM", "WSL2"]:

            if backend not in resultados:
                continue

            dados = resultados[backend]
            dados = dados[dados["Tipo"] == tipo]

            valores = dados[coluna].dropna()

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

        plt.title(
            f"Comparação de desempenho do disco - {tipo.upper()}"
        )

        plt.ylabel(descricao)
        plt.xlabel("Backend")
        plt.grid(axis="y", linestyle="--", alpha=0.4)

        plt.tight_layout()

        nome_arquivo = f"comparacao_disco_{tipo}_{coluna}.png"

        plt.savefig(
            os.path.join(pasta, nome_arquivo),
            dpi=300
        )

        plt.show()

print("\nAnálise do disco concluída!")
