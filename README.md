# Avaliação Experimental do Docker VMM

## 1. Sobre o projeto

Este projeto apresenta uma avaliação experimental do desempenho do Docker utilizando dois backends de virtualização: *Docker VMM* e *WSL2*.

O objetivo é comparar o comportamento dos dois backends na execução de contêineres Docker, considerando diferentes cargas de trabalho e condições de execução.

Os experimentos foram realizados em um mesmo ambiente computacional, mantendo as configurações de hardware, sistema operacional, versão do Docker, imagem utilizada e parâmetros de execução, de modo a garantir condições equivalentes de comparação.

## 2. Objetivos

O projeto busca responder às seguintes questões de pesquisa:

- *RQ1:* Como o backend de virtualização influencia o tempo de inicialização dos contêineres?
- *RQ2:* Como os backends Docker VMM e WSL2 se comportam em cargas de trabalho de CPU, memória, disco e rede?
- *RQ3:* Como o aumento da quantidade de contêineres e da concorrência influencia o desempenho das execuções?

## 3. Ambiente experimental

Os experimentos foram realizados no seguinte ambiente:

| Componente | Configuração |
|---|---|
| Processador | AMD Ryzen 5 4600G |
| Memória RAM | 13 GiB |
| Sistema operacional | Windows 11 |
| Docker Desktop | 4.95.0 |
| Docker Engine | 29.8.2 |
| Imagem utilizada | docker-vmm-bench:1.0 |
| Sistema da imagem | Ubuntu 24.04 |
| Backends avaliados | Docker VMM e WSL2 |

### Ferramentas utilizadas

- *Docker:* execução e gerenciamento dos contêineres.
- *PowerShell:* execução dos experimentos e coleta dos dados.
- *Sysbench:* realização dos testes de CPU, memória e disco.
- *Iperf3:* avaliação do desempenho de rede.
- *Python:* processamento dos dados, cálculo das estatísticas e geração dos gráficos.
- *Pandas:* leitura e organização dos arquivos CSV.
- *Matplotlib:* geração das visualizações comparativas.

## 4. Experimentos realizados

Foram desenvolvidos sete experimentos:

| Experimento | Objetivo |
|---|---|
| Inicialização | Medir o tempo de inicialização dos contêineres. |
| CPU | Avaliar o desempenho em operações de processamento. |
| Memória | Avaliar a taxa de transferência em operações de memória. |
| Disco | Medir o desempenho de leitura e escrita. |
| Rede | Comparar a vazão de comunicação entre contêineres. |
| Quantidade de contêineres | Avaliar o comportamento com 1, 2, 4 e 8 contêineres. |
| Concorrência | Comparar execuções sequenciais e simultâneas. |

Cada condição experimental foi submetida a 30 repetições válidas, em cada backend.

Os testes foram executados separadamente para cada backend, evitando a execução simultânea de experimentos diferentes.

## 5. Configurações dos experimentos

Para manter a equivalência entre os ambientes, foram adotadas as seguintes configurações:

- Limite de CPU por contêiner: 2 CPUs.
- Limite de memória por contêiner: 2 GiB.
- Imagem Docker: docker-vmm-bench:1.0.
- Ferramentas e cargas de trabalho equivalentes nos dois backends.
- 30 repetições válidas por condição experimental.

Os parâmetros específicos de cada teste estão documentados na seção de metodologia do projeto.


## 6. Como executar os experimentos

### 6.1. Pré-requisitos

Antes de executar os experimentos, é necessário possuir:

- Windows com Docker Desktop instalado.
- PowerShell.
- Python 3 instalado.
- Docker Desktop configurado com o backend que será avaliado.

### 6.2. Clonar o repositório

powershell
git clone https://github.com/victorfariaz/Docker-VMM.git


Acesse a pasta do projeto:

powershell
cd avaliacao-docker-vmm


### 6.3. Construir a imagem Docker

Acesse a pasta que contém o Dockerfile e execute:

powershell
docker build -t docker-vmm-bench:1.0 .


A imagem deve ser construída no ambiente de cada backend utilizado nos experimentos.

### 6.4. Configurar o backend

No Docker Desktop, acesse:

*Settings → General*

Selecione o backend que será avaliado e aplique as alterações. Aguarde a reinicialização do Docker Desktop.

Em seguida, ajuste a variável $Backend no arquivo 00-config.ps1 para identificar corretamente o ambiente utilizado:

- Docker VMM
- WSL2

Essa variável identifica o backend nos arquivos de resultados. A seleção efetiva do backend deve ser realizada nas configurações do Docker Desktop.

### 6.5. Executar os scripts

Com o Docker Desktop iniciado e o backend configurado, execute os scripts individualmente pelo PowerShell.

Exemplo:

powershell
.\scripts\cpu.ps1


Os demais experimentos seguiram o mesmo procedimento, utilizando seus respectivos arquivos .ps1.


## 7. Análise dos resultados

Os dados coletados pelos experimentos são armazenados em arquivos CSV.

Os scripts Python realizam o processamento desses dados, filtram as execuções válidas, calculam as estatísticas descritivas e geram gráficos comparativos entre os backends.

As estatísticas utilizadas são:

- Média;
- Mediana;
- Desvio padrão;
- Valor mínimo;
- Valor máximo.

### 7.1. Instalar as dependências

Na pasta do projeto, execute:

powershell
pip install -r analise\requirements.txt


### 7.2. Gerar os gráficos

Execute individualmente os scripts de análise.

Exemplo:

powershell
python .\analise\grafico_cpu.py


Os demais arquivos seguem a mesma lógica

Os gráficos gerados permitem visualizar e comparar os resultados obtidos nos dois backends.

## 8. Resultados

Os resultados experimentais estão organizados no diretório resultados/.

A interpretação dos resultados e as conclusões da avaliação são apresentadas no relatório do projeto.

## 9. Autoria

Projeto desenvolvido como parte das atividades acadêmicas do curso de *CST em Redes de Computadores*

*Curso:* CST em Redes de Computadores  
*Instituição:* Instituto Federal da Paraíba (IFPB) – Campus João Pessoa  
*Disciplina:* Avaliação de Desempenho em Redes de Computadores

*Autores:*
- Maricléia da Silva Nascimento
- Victor Nemuel Linhares Farias 

---
