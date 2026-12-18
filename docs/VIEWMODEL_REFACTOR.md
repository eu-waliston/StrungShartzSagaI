# Viewmodel FPS: rigs e armas originais

## Arquitetura

O viewmodel utiliza somente os assets que já faziam parte do jogo:

- Mãos e animações: `addons/fps-hands/`.
- Armas: modelos FBX e texturas PBR em `assets/guns/`.
- Controlador único: `scripts/hands_rig.gd`.
- Perfis editáveis: `resources/viewmodels/*.tres`.

A integração PSX/Quaternius e os fallbacks de braços e armas procedurais foram removidos. Não existe alternância entre sistemas de mãos em tempo de execução.

## Responsabilidades

### `hands_rig.gd`

Seleciona o rig antigo por categoria (`ak`, `smg45`, `c19` ou `knife`), preserva o transform de importação, oculta a arma de demonstração, ativa o AnimationTree e encaixa o modelo FBX do jogo nas palmas do esqueleto.

Animações utilizadas: `take`, `idle`, `fire`, `reload` e `reload_full`, conforme os estados existentes nos rigs.

### `weapon_view_profile.gd`

Cada arquivo `.tres` define um perfil independente, editável pelo Inspector:

| Grupo | Ajustes |
|---|---|
| Modelo original | ID FBX, escala, rotação, nós ocultos e tonalização |
| Rig das mãos | categoria, empunhadura de uma/duas mãos, grip direito/esquerdo e offset |
| Posição FPS | escala do viewmodel, posição hip-fire, centralização, rotação e referência ADS |

Nos vetores `right_grip` e `left_grip`, X representa a fração de profundidade, Y a fração de altura e Z um offset horizontal em metros.

O enquadramento padrão usa `hip_position = Vector3(0.02, -0.30, -0.58)`. Um valor Z mais negativo afasta o conjunto da câmera; a mesma profundidade é preservada durante ADS para manter o alinhamento da mira.

## Perfis de armas

| Perfil | Modelo original | Rig |
|---|---|---|
| `sr44.tres` | Sniper | AK |
| `m81.tres` | M4A1 | AK |
| `vk9.tres` | AK-47 | AK |
| `p9.tres` | Pistol_MK | C19 |
| `s12.tres` | Shotgun | AK |
| `ax50.tres` | Sniper ampliado | AK |
| `mp7.tres` | GreaseGun | SMG45 |
| `lmg.tres` | Suomi_KP | AK |
| `mag44.tres` | Flare Gun | C19 |

## Fluxo de validação

1. Abrir o projeto e aguardar a importação dos FBX existentes.
2. Executar o jogo pelo editor Godot.
3. Testar as nove armas, incluindo saque, idle, disparo, recarga e ADS.
4. Testar o arremesso de granadas com o rig da faca.
5. Ajustar cada recurso `.tres` pelo Inspector e validar novamente.

A confirmação visual final precisa ser realizada no Godot Editor; este ambiente de edição do repositório não possui a engine para renderizar e inspecionar as poses em execução.
