
import pandas as pd
import matplotlib.pyplot as plt
import os
import re

# Pasta dos resultados
pasta = r"C:\Users\Marizoca\Desktop\resultados\analise-docker"

arquivos = {
    "Docker VMM": os.path.join(pasta, "concorrencia_docker_vmm.csv"),
    "WSL2": os.path.join(pasta, "concorrencia_wsl2.csv")
}

metricas = {
    "SomaEventosPorSegundo": "Eventos por segundo (total)",
    "MediaEventosPorSegundo": "Eventos por segundo (média por container)",
    "LatenciaMediaMs": "Latência média (ms)",
    "LatenciaP95Ms": "Latência P95 (ms)",
    "TempoTotalSegundos": "Tempo total (segundos)"
}

resultados = {}


def codigos_validos(valor, quantidade):
    """
    Verifica se todos os containers tiveram código de saída zero.
    Espera encontrar um código para cada container.
    """
    codigos = re.findall(r"\d+", str(valor))

    return (
        len(codigos) == quantidade
        and all(int(codigo) == 0 for codigo in codigos)
    )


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

    # Converter campos numéricos
    colunas_numericas = [
        "SomaEventosPorSegundo",
        "MediaEventosPorSegundo",
        "LatenciaMediaMs",
        "LatenciaP95Ms",
        "TempoTotalSegundos",
        "TarefasSimultaneas",
        "QuantidadeContainers"
    ]

    for coluna in colunas_numericas:
        df[coluna] = pd.to_numeric(
            df[coluna].astype(str).str.replace(",", ".", regex=False),
            errors="coerce"
        )

    # Filtrar sucesso
    df["Sucesso"] = (
        df["Sucesso"].astype(str).str.strip().str.lower()
    )

    df = df[df["Sucesso"].isin(["true", "1", "sim"])].copy()

    # Conferir os códigos de saída dos quatro containers
    df["CodigosValidos"] = df.apply(
        lambda linha: codigos_validos(
            linha["CodigosSaida"],
            int(linha["QuantidadeContainers"])
        ) if pd.notna(linha["QuantidadeContainers"]) else False,
        axis=1
    )

    df = df[df["CodigosValidos"]].copy()

    # Manter somente condições 1 e 4
    df = df[df["TarefasSimultaneas"].isin([1, 4])]

    resultados[backend] = df


# Exibir estatísticas
print("\n" + "=" * 65)
print("ANÁLISE DE DESEMPENHO - CONCORRÊNCIA")
print("=" * 65)

for backend, df in resultados.items():

    print(f"\nBACKEND: {backend}")
    print("-" * 65)

    for tarefas in [1, 4]:

        dados = df[df["TarefasSimultaneas"] == tarefas]

        print(f"\nTAREFAS SIMULTÂNEAS: {tarefas}")
        print(f"Repetições válidas: {len(dados)}")

        if dados.empty:
            print("Nenhum resultado válido encontrado.")
            continue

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
for coluna, descricao in metricas.items():

    plt.figure(figsize=(9, 5))

    posicoes = [0, 1]
    largura = 0.35

    dados_grafico = {}

    for backend in ["Docker VMM", "WSL2"]:

        if backend not in resultados:
            continue

        df = resultados[backend]

        medias = []
        desvios = []

        for tarefas in [1, 4]:

            valores = df.loc[
                df["TarefasSimultaneas"] == tarefas,
                coluna
            ].dropna()

            medias.append(
                valores.mean() if not valores.empty else float("nan")
            )

            desvios.append(
                valores.std() if len(valores) > 1 else 0
            )

        dados_grafico[backend] = (medias, desvios)

    for i, backend in enumerate(["Docker VMM", "WSL2"]):

        if backend not in dados_grafico:
            continue

        medias, desvios = dados_grafico[backend]

        deslocamento = (i - 0.5) * largura

        plt.bar(
            [p + deslocamento for p in posicoes],
            medias,
            width=largura,
            yerr=desvios,
            capsize=5,
            label=backend
        )

    plt.xticks(posicoes, ["1 tarefa simultânea", "4 tarefas simultâneas"])
    plt.xlabel("Condição experimental")
    plt.ylabel(descricao)
    plt.title(f"Comparação de concorrência - {descricao}")
    plt.legend()
    plt.grid(axis="y", linestyle="--", alpha=0.4)

    plt.tight_layout()

    nome_arquivo = f"comparacao_concorrencia_{coluna}.png"

    plt.savefig(
        os.path.join(pasta, nome_arquivo),
        dpi=300
    )

    plt.show()

print("\nAnálise de concorrência concluída!")
