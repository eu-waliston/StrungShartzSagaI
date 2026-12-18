<img width="1672" height="941" alt="background" src="https://github.com/user-attachments/assets/2b8986d0-e000-47d2-81b6-173434b52cb8" />

> **A precisão é sua única vantagem. Cada disparo conta.**

**StrungShartz Saga I** é um jogo de tiro em primeira pessoa com foco em combate de longa distância, desenvolvido na **Godot Engine 4.3+**. Assuma uma posição fixa, controle sua respiração, escolha o armamento certo e sobreviva a ondas progressivamente mais perigosas de inimigos.

---

## 🎯 Sobre o jogo

Diferente de um FPS tradicional, aqui você não percorre o mapa livremente: o desafio é dominar o campo de batalha a partir de uma posição estratégica. Os inimigos avançam em ondas e exigem atenção, precisão e decisões rápidas.

O jogo combina mecânicas de sniper, diferentes categorias de armas, balística, gerenciamento de munição e adversários com comportamentos distintos.

## ✨ Principais recursos

- **Combate por ondas:** enfrente grupos de inimigos com diferentes funções e estilos de combate.
- **Nove armas disponíveis:** rifles, DMR, carabina, pistola, escopeta, arma antimaterial, submetralhadora, metralhadora leve e pistola de sinalização.
- **Mecânicas de precisão:** luneta, níveis de zoom, controle da respiração, sway, recuo e dispersão dos disparos.
- **Balística:** projéteis com trajetória e queda, além de características específicas por arma.
- **Granadas:** segure o comando para carregar o arremesso e solte para lançar.
- **Inimigos com comportamentos distintos:** fuzileiros, corredores, unidades pesadas, granadeiros e snipers.
- **Interface de combate:** minimapa configurável, informações de combate e câmera de abate em câmera lenta.
- **Configurações persistentes:** sensibilidade, FOV, volume, qualidade gráfica e opções de acessibilidade/visualização são salvas localmente.
- **Modelos 3D personalizáveis:** use modelos externos em GLB e FBX.

## 🔫 Arsenal

| Tecla | Arma | Categoria |
|:---:|---|---|
| 1 | SR-44 | Rifle de ferrolho |
| 2 | M-81 | DMR |
| 3 | VK-9 | Carabina |
| 4 | P-9 | Pistola |
| 5 | S-12 | Escopeta |
| 6 | AX-50 | Antimaterial .50 |
| 7 | MP-7 | Submetralhadora silenciada |
| 8 | KR-100 | Metralhadora leve |
| 9 | Flare Gun | Pistola de sinalização |

A AX-50 possui capacidade de atravessar alvos, enquanto cada arma apresenta parâmetros próprios de cadência, recuo, dispersão, munição e zoom.

## 🎮 Controles

| Ação | Tecla / comando |
|---|---|
| Mirar | Movimento do mouse |
| Atirar | Botão esquerdo do mouse |
| Ativar/desativar luneta | Botão direito do mouse |
| Aproximar / afastar zoom | Roda do mouse |
| Alternar nível de zoom | Z |
| Segurar a respiração | Shift |
| Recarregar | R |
| Selecionar armas | Teclas 1 a 9 |
| Preparar e lançar granada | Segurar e soltar G |
| Pausar | Esc |

> **Dica:** use a luneta e segure Shift para estabilizar a mira. A respiração é limitada, então escolha o momento do disparo.

## 🚀 Como executar

### Requisitos

- [Godot Engine 4.3 ou superior](https://godotengine.org/download/)
- Versão padrão da Godot com suporte ao renderizador **Forward+**
- Sistema operacional compatível com a Godot

### Executando localmente

1. Clone o repositório:

   ```bash
   git clone https://github.com/eu-waliston/StrungShartzSagaI.git
   ```

2. Abra o projeto na Godot:
   - Inicie o Godot Project Manager.
   - Selecione **Importar**.
   - Escolha o arquivo `project.godot` dentro da pasta clonada.

3. Execute o projeto pressionando **F6** para a cena atual ou **F5** para iniciar pela cena principal.

A cena inicial do projeto é o menu principal.

## 🧩 Viewmodel: mãos e armas originais

O jogo utiliza os rigs animados originais do addon **FPS Hands** em `addons/fps-hands/` e os modelos FBX com materiais PBR de `assets/guns/`. Um controlador compartilhado atende todas as armas. A arma mantém sua pose e escala de viewmodel; os braços são ajustados para alcançar os pontos de empunhadura por meio de `TwoBoneIK3D`, executado pelo ciclo de `SkeletonModifier3D` depois da animação. Os alvos usam os ossos `R_wrist` e `L_wrist`, que são as raízes das mãos e dos dedos. A arma de demonstração embutida nos rigs fica oculta.

O padrão é semântico e comum ao arsenal:

- **Uma mão:** pistolas e armas de empunhadura principal única usam somente o anchor da mão direita.
- **Duas mãos:** rifles, carabinas, escopetas e submetralhadoras usam a mão direita como empunhadura principal e a esquerda como apoio.
- **Escala preservada:** o modelo é normalizado pelo tamanho de referência do rig. A distância entre as mãos orienta a arma, mas não estica nem aumenta o modelo para forçar o encaixe.
- **Mãos seguindo a arma:** os pontos de empunhadura são convertidos para o espaço do esqueleto e usados como alvos das cadeias de braço. A animação original continua controlando os dedos.

O sistema está concentrado em:

- `scripts/hands_rig.gd`: identifica as cadeias dos braços, cria alvos de empunhadura e aplica `TwoBoneIK3D` depois da animação, controlando também o ciclo de recarga.
- `scripts/weapon_view_profile.gd`: define o modo de empunhadura e os ajustes visuais editáveis.
- `resources/viewmodels/`: um perfil `.tres` por arma, com anchors no mesmo padrão de coordenadas.
- `scripts/assets_lib.gd`: carrega os FBX originais e materiais PBR.

### Padrão dos anchors

Nos perfis, `right_grip` e `left_grip` usam a mesma convenção: **X** é a profundidade ao longo da arma (0 = coronha, 1 = cano), **Y** é a altura (0 = parte inferior, 1 = topo) e **Z** é um pequeno ajuste lateral em metros. `grip_mode` define se a mão de apoio participa do alinhamento. `grip_scale_multiplier` serve apenas para corrigir o tamanho visual de uma arma específica; não é usado para compensar a distância entre as mãos.

Abra `resources/viewmodels/` no FileSystem do Godot e selecione, por exemplo, `vk9.tres`. No Inspector, ajuste o modo de empunhadura, os anchors, a escala visual, a posição hip-fire e a referência ADS. A convenção é a mesma para todas as armas.

Dano, munição, cadência, recuo, dispersão e balística continuam separados em `scripts/weapons.gd`. Os assets existentes em `addons/fps-hands/` e `assets/guns/` são usados diretamente; não é necessário importar um novo pacote de mãos ou armas.

## 🗂️ Estrutura do projeto

```text
StrungShartzSagaI/
├── addons/fps-hands/  # Rigs e animações originais de mãos
├── assets/guns/       # Modelos FBX e texturas PBR originais
├── resources/
│   └── viewmodels/    # Perfis visuais individuais por arma
├── docs/              # Documentação técnica
├── scenes/            # Cenas do jogo
├── scripts/           # Lógica, sistemas e mecânicas
├── icon.svg           # Ícone do projeto
├── project.godot      # Configuração principal da Godot
└── README.md
```

## ⚙️ Configurações

As opções podem ser ajustadas no menu do jogo e são armazenadas localmente:

- Sensibilidade do mouse
- Campo de visão (FOV)
- Volume geral
- Qualidade gráfica
- Período do dia
- Minimapa
- Câmera de abate
- Inversão do eixo vertical
- Tremor de câmera

## 🛠️ Tecnologias

- **Engine:** Godot Engine 4.3+
- **Linguagem:** GDScript
- **Renderização:** Forward+
- **Modelos de armas:** FBX com materiais PBR e FBX

## 📌 Desenvolvimento

StrungShartz Saga I é um projeto independente em desenvolvimento. O repositório reúne a implementação das mecânicas de combate, sistemas de armas, inteligência dos inimigos, interface e recursos de personalização.

Sugestões, relatos de bugs e contribuições são bem-vindos por meio das [Issues](https://github.com/eu-waliston/StrungShartzSagaI/issues).

---

<div align="center">

**STRUNGSHARTZ SAGA I**

*Encontre o alvo. Controle a respiração. Faça o disparo valer.*

Desenvolvido por [eu-waliston](https://github.com/eu-waliston).

</div>
