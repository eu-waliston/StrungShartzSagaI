<img width="1672" height="941" alt="background" src="https://github.com/user-attachments/assets/2b8986d0-e000-47d2-81b6-173434b52cb8" />

> **A precisão é sua única vantagem. Cada disparo conta.**

**StrungShartz Saga I** é um jogo de tiro em primeira pessoa com foco em combate de longa distância, desenvolvido na **Godot Engine 4.3+**. Assuma uma posição fixa, controle sua respiração, escolha o armamento certo e sobreviva a ondas progressivamente mais perigosas de inimigos.

---

## 🎯 Sobre o jogo

Diferente de um FPS tradicional, aqui você não percorre o mapa livremente: o desafio é dominar o campo de batalha a partir de uma posição estratégica. Os inimigos avançam em ondas e exigem atenção, precisão e decisões rápidas.

## ✨ Principais recursos

- **Combate por ondas:** enfrente grupos de inimigos com diferentes funções e estilos de combate.
- **Nove armas disponíveis:** rifles, DMR, carabina, pistola, escopeta, arma antimaterial, submetralhadora, metralhadora leve e revólver.
- **Mecânicas de precisão:** luneta, níveis de zoom, controle da respiração, sway, recuo e dispersão.
- **Balística:** projéteis com trajetória e queda, além de características específicas por arma.
- **Granadas:** segure o comando para carregar o arremesso e solte para lançar.
- **Inimigos com comportamentos distintos:** fuzileiros, corredores, unidades pesadas, granadeiros e snipers.
- **Interface de combate:** minimapa configurável, informações de combate e câmera de abate em câmera lenta.
- **Configurações persistentes:** sensibilidade, FOV, volume, qualidade gráfica e opções de visualização salvas localmente.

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

## 🎮 Controles

| Ação | Tecla / comando |
|---|---|
| Mirar | Movimento do mouse |
| Atirar | Botão esquerdo |
| Luneta | Botão direito |
| Zoom | Roda do mouse |
| Alternar nível de zoom | Z |
| Segurar a respiração | Shift |
| Recarregar | R |
| Selecionar armas | Teclas 1 a 9 |
| Preparar e lançar granada | Segurar e soltar G |
| Pausar | Esc |

## 🚀 Como executar

1. Instale [Godot Engine 4.3 ou superior](https://godotengine.org/download/).
2. Clone o repositório:
   ```bash
   git clone https://github.com/eu-waliston/StrungShartzSagaI.git
   ```
3. Abra `project.godot` pelo Godot Project Manager.
4. Execute com F5.

## 🧩 Viewmodel: mãos e armas originais

O jogo utiliza os rigs animados do addon **FPS Hands** em `addons/fps-hands/` e os modelos FBX originais em `assets/guns/`. Os rigs de rifle, submetralhadora, pistola e faca são selecionados por categoria; a arma visível é encaixada nos pontos de empunhadura do esqueleto. A arma de demonstração embutida nos rigs fica oculta.

O sistema está concentrado em:

- `scripts/hands_rig.gd`: carrega os rigs, controla as animações e encaixa a arma.
- `scripts/weapon_view_profile.gd`: define os ajustes visuais editáveis.
- `resources/viewmodels/`: um perfil `.tres` por arma.
- `scripts/assets_lib.gd`: carrega FBX e materiais PBR originais.

### Ajustar pelo Inspector

Abra `resources/viewmodels/` no FileSystem do Godot e selecione, por exemplo, `vk9.tres`. No Inspector, altere a escala, os pontos de empunhadura, o offset do encaixe, a posição hip-fire, a rotação e a referência ADS. Cada arma tem seu próprio perfil, então um ajuste não desloca o arsenal inteiro.

Dano, munição, cadência, recuo e balística continuam em `scripts/weapons.gd`, separados da apresentação visual. Os assets existentes em `addons/fps-hands/` e `assets/guns/` são utilizados diretamente; não é necessário executar importador externo.

## 🗂️ Estrutura do projeto

```text
StrungShartzSagaI/
├── addons/fps-hands/     # Rigs e animações originais de mãos
├── assets/guns/          # FBX de armas e texturas PBR
├── resources/viewmodels/ # Perfis visuais editáveis por arma
├── docs/                 # Documentação técnica
├── scenes/               # Cenas do jogo
├── scripts/              # Lógica, sistemas e mecânicas
├── icon.svg
└── project.godot
```

## ⚙️ Configurações

As opções do menu incluem sensibilidade do mouse, FOV, volume, qualidade gráfica, período do dia, minimapa, câmera de abate, inversão vertical e tremor de câmera.

## 🛠️ Tecnologias

- **Engine:** Godot Engine 4.3+
- **Linguagem:** GDScript
- **Renderização:** Forward+
- **Modelos de armas:** FBX com materiais PBR

## 📌 Desenvolvimento

StrungShartz Saga I é um projeto independente em desenvolvimento. O repositório reúne mecânicas de combate, sistemas de armas, inteligência dos inimigos, interface e personalização.

Sugestões, relatos de bugs e contribuições podem ser enviados pelas [Issues](https://github.com/eu-waliston/StrungShartzSagaI/issues).

---

<div align="center">

**STRUNGSHARTZ SAGA I**

*Encontre o alvo. Controle a respiração. Faça o disparo valer.*

Desenvolvido por [eu-waliston](https://github.com/eu-waliston).

</div>
