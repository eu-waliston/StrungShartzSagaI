# Refatoração do viewmodel

O viewmodel agora separa as responsabilidades:

- `RigHands` carrega o rig PSX e controla as animações. O ponto de origem é calculado pelo osso camera do Skeleton3D: usamos somente sua posição de repouso para remover o deslocamento vertical de autoria, sem aplicar a rotação lateral desse osso ao viewmodel FPS.
- `WeaponRoot` posiciona cada modelo de arma sem deformar ou redimensionar o rig.
- `AssetsLib` carrega armas do pack Quaternius mantendo os materiais importados.
- `weapons.gd` mantém os atributos de gameplay e guarda apenas o perfil visual de cada arma.

## Importar os assets

Os arquivos binários dos packs são distribuídos separadamente dos scripts. Execute na raiz do projeto:

```bash
python3 tools/import_viewmodel_assets.py \
  --arms-zip "/caminho/psx-first-person-arms-free-game-assets.zip" \
  --guns-zip "/caminho/Ultimate Gun Pack by Quaternius.zip"
```

O importador copia o rig animado para `assets/first_person/arms_rig.glb` e os nove modelos FBX selecionados para `assets/weapons/quaternius/`. Abra o projeto no Godot 4.3+ e aguarde a importação automática.

## Perfis visuais

Cada entrada em `scripts/weapons.gd` usa:

- `model`: identificador `q:<nome-do-arquivo-sem-extensão>`.
- `legacy_model`: fallback para os modelos FBX que já existiam no projeto.
- `view_length`: comprimento visual desejado em unidades do mundo.
- `view_position`: posição do socket no espaço do viewmodel.

O pack Quaternius usa o eixo X como eixo longitudinal nos modelos selecionados, com o cano no sentido +X. O código aplica uma rotação de 90° em Y para orientar o cano para -Z, a direção frontal da câmera Godot. O rig PSX é escalado para 0,36 e deslocado para dentro do campo de visão; os sockets das armas usam posição aproximada (0.057, -0.16, -0.58) no espaço local da câmera do jogo. Ajuste essa posição por arma conforme o enquadramento real. Ajustes específicos podem usar `view_rotation_degrees`, `view_socket_rotation_degrees`, `muzzle_positive_x` e `sight_height`.

## Animações do rig PSX

O rig usa os clips existentes no GLB: `finger_gun_idle`, `finger_gun_fire`, `finger_gun_fix`, `guard_draw`, `knife_draw`, `knife_idle` e `knife_hit_01`. O sistema retorna à pose idle quando uma animação de ação termina.

Se o GLB ainda não estiver importado, o código mantém o addon de mãos anterior como fallback. Isso permite abrir o projeto antes de executar o importador, sem perder o viewmodel atual.

## Créditos e licenças

Consulte `assets/first_person/ASSET_CREDITS.md` e `assets/weapons/quaternius/License.txt` após importar os arquivos. O pack Quaternius fornecido declara CC0 1.0 Universal. O pack PSX First Person Arms fornecido é identificado como CC0 na página do autor.
