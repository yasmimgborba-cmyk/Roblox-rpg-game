# Slime Hunter (Roblox)

Simulador RPG de caçar slimes. O jogador ataca monstros, ganha moedas, compra espadas, abre ovos de pets, desbloqueia mundos e renasce para ficar mais forte. Feito para gerar Robux com gamepasses, produtos e Premium Payouts.

## Loop do jogo

1. Nascer na **Vila Inicial** (fonte, ferreiro e barracas de ovos).
2. Ir para o **Green Meadows** e atacar slimes (clique ou toque em qualquer lugar: o golpe acerta o monstro mais próximo).
3. Ganhar moedas. Quem ajuda a derrotar um monstro ganha uma parte, proporcional ao dano causado.
4. Comprar espadas no ferreiro e abrir ovos para ganhar pets (cada pet soma dano).
5. Desbloquear o próximo mundo no menu **Mundos**.
6. Renascer para ganhar bônus permanente de moedas (mantém mundos e pets).

## Mundos

| Mundo | Preço | Monstros |
|---|---|---|
| Green Meadows | grátis | Green Slime, Blue Slime, Cogumelo Bravo |
| Crystal Forest | 5K | Magic Slime, Crystal Slime |
| Frozen Kingdom | 25K | Ice Slime, Snow King |
| Lava Lands | 100K | Lava Slime, Golem de Magma |
| Dragon Realm | 500K | Dragon Slime, Dragão Ancião (boss) |

Cada mundo é um anel em volta da vila, com visual próprio e uma barreira mágica até ser desbloqueado.

## Como o jogo gera dinheiro

| Fonte | Itens | Onde configurar |
|---|---|---|
| **Gamepasses** | VIP, +2 Pets Equipados, Ataque Automático, 2x Moedas, 2x Sorte | `Config.GamePasses` |
| **Developer Products** | 3 pacotes de moedas, Boost 2x Moedas e Boost 2x Sorte (15 min) | `Config.DevProducts` |
| **Premium Payouts** | O Roblox paga pelo tempo de assinantes no jogo (automático) | — |

**Regra dos ovos (itens aleatórios pagos):** como dá para comprar moedas com Robux, as chances de cada pet aparecem em cima de cada ovo, antes da compra. Nos países onde a lei restringe isso, o jogo esconde os produtos que ligam Robux aos ovos (moedas, boosts e 2x Sorte), e os ovos ficam só com moedas ganhas jogando.

## Estrutura

```
src/shared/Config.lua                       → todos os números: armas, mundos, monstros, ovos, Robux
src/server/Main.server.lua                  → liga tudo e cria os Remotes
src/server/Services/DataService.lua         → salvamento com trava de sessão
src/server/Services/MonetizationService.lua → gamepasses, compras, boosts, regras de itens aleatórios
src/server/Services/CombatService.lua       → monstros, ataque, divisão de recompensa
src/server/Services/PetService.lua          → ovos, mochila, equipar pets
src/server/Services/WorldService.lua        → desbloquear, teleportar, barreiras
src/server/Services/WeaponService.lua       → espada na mão e placa VIP
src/server/Services/MapBuilder.lua          → gera o mapa inteiro (terreno, mundos, vila, barracas)
src/client/UI.client.lua                    → HUD, menus, ataque, números de dano, abertura de ovo
src/client/PetFollow.client.lua             → pets seguindo os jogadores
src/client/ZoneAmbience.client.lua          → clima por mundo, barreiras e cadeados
```

O servidor decide tudo (dano, moedas, compras, ovos). O cliente só pede ações.

## Passo a passo

### 1. Colocar no Roblox Studio
- **Rojo:** `rojo serve` nesta pasta e *Connect* no plugin.
- **Claude Code + Studio MCP:** peça para colocar o projeto no Studio seguindo o `default.project.json`.

### 2. Publicar e liberar o salvamento
*File > Publish to Roblox* e ative **Enable Studio Access to API Services** em *Game Settings > Security*. No Studio o jogo salva num banco separado (`SlimeHunter_v1_Studio`).

### 3. Criar os itens pagos
No [Creator Dashboard](https://create.roblox.com) → seu jogo → **Monetization**: crie os 5 gamepasses e os 5 developer products e cole os IDs no `Config.lua` (onde está `Id = 0`). A loja mostra o preço real do Roblox sozinha.

### 4. Testar
Rode o jogo e confira no *Output* que não há erros. Teste: atacar, comprar espada, abrir ovo, equipar pet, desbloquear Crystal Forest, teleportar e renascer.

## Próximos passos sugeridos

- Gemas (segunda moeda) e ovos premium
- Missões diárias, recompensa diária e ranking
- Combinar pets repetidos para evoluir
- Modelos 3D próprios para slimes e pets (Blender)

## Modelos da Creator Store

O `MapBuilder` carrega alguns modelos grátis da Creator Store (árvores, arbustos, flores, cogumelos e árvores secas) com `InsertService:LoadAsset`. Os IDs ficam na tabela `STORE_ASSETS`. Todos são grátis, sem scripts e de criadores verificados. Se um modelo não carregar, aparece um aviso no Output e o jogo usa o enfeite feito por código.

Para funcionar, ligue *Enable Studio Access to API Services*. Se aparecer aviso de permissão no Output, abra cada ID na Creator Store e clique em **Get** para colocar o modelo no seu inventário.
