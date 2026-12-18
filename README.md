<img width="1672" height="941" alt="background" src="https://github.com/user-attachments/assets/2b8986d0-e000-47d2-81b6-173434b52cb8" />

> **A precisão é sua única vantagem. Cada disparo conta.**

**StrungShartz Saga I** é um jogo de tiro em primeira pessoa com foco em combate de longa distância, desenvolvido na **Godot Engine 4.3+**. Assuma uma posição fixa, controle sua respiração, escolha o armamento certo e sobreviva a ondas progressivamente mais perigosas de inimigos.

---

## 🎯 Sobre o jogo

Diferente de um FPS tradicional, aqui você não percorre o mapa livremente: o desafio é dominar o campo de batalha a partir de uma posição estratégica. Os inimigos avançam em ondas e exigem atenção, precisão e decisões rápidas.

O jogo combina mecânicas de sniper, diferentes categorias de armas, balística, gerenciamento de munição e adversários com comportamentos distintos.

## ✨ Principais recursos

- **Combate por ondas:** enfrente grupos de inimigos com diferentes funções e estilos de combate.
- **Nove armas disponíveis:** rifles, DMR, carabina, pistola, escopeta, arma antimaterial, submetralhadora, metralhadora leve e revólver.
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
| 9 | Magnum .44 | Revólver |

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

O jogo utiliza os rigs animados originais do addon **FPS Hands** em `addons/fps-hands/` e os modelos FBX com materiais PBR de `assets/guns/`. Os rigs de rifles, submetralhadoras, pistolas e faca são selecionados por categoria; a arma visível do jogo é encaixada nos pontos de empunhadura do esqueleto. A arma de demonstração embutida nos rigs fica oculta.

O sistema está concentrado em:

- `scripts/hands_rig.gd`: carrega os rigs, controla as animações e encaixa a arma.
- `scripts/weapon_view_profile.gd`: define os ajustes visuais editáveis.
- `resources/viewmodels/`: um perfil `.tres` independente por arma.
- `scripts/assets_lib.gd`: carrega os FBX originais e materiais PBR.

### Ajustar pelo Inspector

Abra `resources/viewmodels/` no FileSystem do Godot e selecione, por exemplo, `vk9.tres`. No Inspector, altere escala, pontos de empunhadura, offset do encaixe, posição hip-fire, rotação e referência ADS. Cada arma tem seu próprio perfil, então o ajuste de uma não desloca as outras.

Dano, munição, cadência, recuo, dispersão e balística continuam separados em `scripts/weapons.gd`. Os assets existentes em `addons/fps-hands/` e `assets/guns/` são usados diretamente; não é necessário importar um novo pacote de mãos ou armas.

## 🗂️ Estrutura do projeto

```text
StrungShartzSagaI/
├── assets/
│   ├── first_person/  # Rig PSX e créditos (importados localmente)
│   └── weapons/       # Modelos externos e pack Quaternius
├── docs/              # Documentação técnica
├── scenes/            # Cenas do jogo
├── scripts/           # Lógica, sistemas e mecânicas
├── tools/             # Utilitários de importação e manutenção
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
