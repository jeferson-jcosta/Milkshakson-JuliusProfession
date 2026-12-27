-- Release notes shown once after an update (MilkshaksonUI:WhatsNew) and by the
-- "What's new" button in Options. Newest first; en = English, pt = Portuguese.
-- At each release: add the new version on top (from CHANGELOG.md).
-- Every update opens with Julius's line (added here, not in each entry).
local ADDON, ns = ...

ns.JULIUS_LINE = {
    en = "> \"This update cost you two cents!\" - Julius",
    pt = "> \"Esta atualização te custou dois centavos!\" - Julius",
}

ns.NOTES = {
    { v = "0.7.0",
      en = {
        "**Save materials:** mark what you don't want to spend on levelling (Felcloth for Mooncloth, for example) and Julius leaves out the recipes that would use it, even when it would go into something you'd have to craft first. Recipes with a cooldown still show: they are what you save for.",
        "**Mark and unmark** with a right click on a material in the list, or in the window with checkboxes: \"Save materials\" at the bottom, `/jp keep` or Options.",
        "**See what was left out:** hover \"Saved\" at the bottom of the window. An item is either saved or marked to sell, never both.",
      },
      pt = {
        "**Guardar materiais:** marque o que você não quer gastar para upar (tecido vil para a Lunatrama, por exemplo) e o Julius tira da lista as receitas que usariam, mesmo quando ele iria para algo que você teria que criar antes. Receitas com recarga continuam aparecendo: é para elas que você guarda.",
        "**Marque e desmarque** com o botão direito num material da lista, ou na janela com caixinhas: \"Guardar materiais\" embaixo, `/jp guardar` ou Opções.",
        "**Veja o que saiu da lista:** passe o mouse em \"Guardados\", embaixo na janela. Um item fica guardado ou marcado para vender, nunca os dois.",
      } },
    { v = "0.6.3",
      en = {
        "**Time to see a trainer:** at the top of your current rank (75/75, 150/150, 225/225) Julius tells you to visit a trainer of the profession to learn the next rank, instead of saying \"Maxed!\".",
        "The \"don't open with this profession\" box only shows at the real top of the profession (300).",
      },
      pt = {
        "**Hora do treinador:** no máximo do seu nível atual (75/75, 150/150, 225/225) o Julius manda procurar um treinador da profissão para aprender o próximo nível, em vez de dizer \"No máximo!\".",
        "Correção: a caixa \"Não abrir com esta profissão\" só aparece no máximo de verdade da profissão (300).",
      } },
    { v = "0.6.2",
      en = {
        "**Lua error at some vendors:** the vendor's name, where the game hides it (a secret value), it is no longer compared (it gave \"attempt to compare a secret string value\" Lua errors).",
      },
      pt = {
        "Correção: **erro de Lua em alguns vendedores:** o nome do vendedor, quando o jogo esconde (valor secreto), não é mais comparado (dava erro \"attempt to compare a secret string value\").",
      } },
    { v = "0.6.1",
      en = {
        "**Action bar errors (\"too many AddOn errors\"):** to dock beside the profession window, Julius looked at every frame on screen, the action bars included, which could block the action buttons in combat. It now skips the game's protected frames and never looks in combat.",
      },
      pt = {
        "Correção: **erros na barra de ações (\"muitos erros de AddOn\"):** para encostar na janela da profissão, o Julius olhava todas as janelas da tela, inclusive as barras de ação, o que podia bloquear os botões em combate. Agora ignora as janelas protegidas do jogo e nunca olha em combate.",
      } },
    { v = "0.6.0",
      en = {
        "**For your characters** (`/jp alts`, the chest button in the header, or Options): for each of your characters, what your OTHER characters can make for it: gear better than what it wears in that slot (item level, its level, an armor or weapon kind it already uses) and the best potion, elixir or food of each kind for its level. Each line says whether the crafter has the materials, another character has them (send by mail), a vendor sells the rest, or what is missing.",
        "**Recipes with a cooldown** (Mooncloth and the like) are never the only suggestion: Julius shows one craft of it (\"x1 · cooldown\") together with the best recipe without a cooldown; once made, it moves to \"On cooldown\" with the time left.",
        "**Options in tabs:** the settings page is grouped by subject instead of one long page.",
      },
      pt = {
        "**Para seus personagens** (`/jp alts`, o botão de baú no topo ou Opções): para cada personagem seu, o que os OUTROS personagens podem criar para ele: equipamento melhor do que ele usa naquele espaço (nível do item, nível dele, um tipo de armadura ou arma que ele já usa) e a melhor poção, elixir ou comida de cada tipo para o nível dele. Cada linha diz se quem cria tem os materiais, se outro personagem tem (mande pelo correio), se um vendedor vende o resto, ou o que falta.",
        "**Receitas com recarga** (Lunatrama e parecidas) nunca são a única sugestão: o Julius mostra uma criação dela (\"x1 · recarga\") junto com a melhor receita sem recarga; depois de criar, ela vai para \"Em recarga\" com o tempo que falta.",
        "**Opções em abas:** a página de configurações fica agrupada por assunto, em vez de uma página longa.",
      } },
    { v = "0.5.0",
      en = {
        "**Sell at a vendor:** mark the profession materials you won't use any more (bag button in the window header, `/jp sell` or Options). Each one shows how many of your recipes use it, and marked items say so in their tooltip.",
        "**\"Sell marked\" at the vendor:** sells them when you click, 12 stacks per click, so everything stays in the vendor's Buyback tab. Never sells by itself, never in combat.",
      },
      pt = {
        "**Vender no vendedor:** marque os materiais de profissão que você não vai mais usar (botão de bolsa no topo da janela, `/jp sell` ou Opções). Cada um mostra quantas receitas suas usam ele, e os marcados avisam no tooltip.",
        "**\"Vender marcados\" no vendedor:** vende quando você clica, 12 pilhas por clique, então tudo fica na aba Recomprar do vendedor. Nunca vende sozinho, nunca em combate.",
      } },
    { v = "0.4.5",
      en = {
        "**Maxed profession:** a happy coin celebrates it, with \"Don't open with this profession\": the window stops opening with it, while item tooltips and favorite alerts keep working. Options > \"Open again for every profession\" undoes it.",
        "**New option \"Open when a profession opens\"** (on): off, the window only opens with `/jp` or the minimap addons menu; tooltips, alerts and trainer learning keep working.",
        "**Recipe quantities always come from the game**, read again every time the profession opens: the game's changes to material counts show up the next time each character opens it.",
      },
      pt = {
        "**Profissão no máximo:** uma moeda feliz comemora, com \"Não abrir com esta profissão\": a janela deixa de abrir com ela, e as dicas nos itens e os alertas de favoritos continuam. Opções > \"Voltar a abrir em todas as profissões\" desfaz.",
        "**Nova opção \"Abrir quando uma profissão abrir\"** (ligada): desligada, a janela só abre com `/jp` ou pelo menu de addons do minimapa; dicas, alertas e o aprendizado no instrutor continuam.",
        "**As quantidades das receitas vêm sempre do jogo**, lidas de novo a cada vez que a profissão abre: as mudanças do jogo nos materiais aparecem na próxima vez que cada personagem abrir.",
      } },
    { v = "0.4.4",
      en = {
        "**Used in:** food buffs without a stat of their own are read too (spell damage, healing, critical strike, +% experience), and food and drink that only heal show it (`+1054 HP`, `+800 Mana`).",
        "**Used in:** numbers with a thousands separator (\"1.054\") and accented words are read right on every system.",
      },
      pt = {
        "**Usado em:** buffs de comida sem atributo próprio também são lidos (dano mágico, cura, acerto crítico, +% de experiência), e comidas e bebidas que só recuperam mostram isso (`+1054 PV`, `+800 Mana`).",
        "Correção: números com separador de milhar (\"1.054\") e palavras com acento são lidos certo em qualquer sistema.",
      } },
    { v = "0.4.3",
      en = {
        "**Used in:** each recipe also shows, short, what the item it makes gives (`+6 Sta +6 Spi` for a food, the stats of gear), from the game in its language.",
      },
      pt = {
        "**Usado em:** cada receita mostra também, resumido, o que o item feito dá (`+6 Vig +6 Esp` numa comida, os atributos de um equipamento), lido do jogo no idioma dele.",
      } },
    { v = "0.4.2",
      en = {
        "**Used in:** recipes your character already learned are shown in green with a check; the quantity keeps the skill colour.",
        "**Game language:** recipes and professions Julius kept while the game was in another language now show their names in the current game language.",
        "**Used in:** a profession opened with the game in two languages no longer lists its recipes twice.",
      },
      pt = {
        "**Usado em:** as receitas que seu personagem já aprendeu aparecem em verde com um check; a quantidade mantém a cor da skill.",
        "**Idioma do jogo:** receitas e profissões que o Julius guardou com o jogo em outro idioma agora aparecem no idioma atual do jogo.",
        "Correção: uma profissão aberta com o jogo em dois idiomas não lista mais as receitas duas vezes.",
      } },
    { v = "0.4.1",
      en = {
        "**Translation packs:** a separate addon can add a new language; the language picker lists it.",
        "**\"Milkshakson-JuliusProfession tried to call a protected function\"** when you right-clicked an item in your bags (opening a box, learning a recipe from a bag). The \"Used in\" tooltip lines no longer make the game treat your bag buttons as touched by an addon; nothing is added to tooltips in combat.",
      },
      pt = {
        "Correção: **\"Milkshakson-JuliusProfession tentou executar uma ação bloqueada\"** ao clicar com o botão direito num item da bolsa (abrir uma caixa, aprender uma receita da bolsa). As linhas \"Usado em\" do tooltip não fazem mais o jogo tratar os botões da bolsa como mexidos por um addon; em combate nada é adicionado ao tooltip.",
        "**Pacotes de tradução:** um addon separado pode adicionar um idioma novo; o seletor de idioma mostra ele.",
      } },
    { v = "0.4.0",
      en = {
        "**Used in (item tooltips):** hover any item, your fish for example, and the tooltip lists the recipes that use it: yours first, coloured by the skill they still give, then your other characters'. From the professions you opened once on each character. Options > Item tooltips (on).",
      },
      pt = {
        "**Usado em (tooltip dos itens):** passe o mouse em qualquer item, seus peixes por exemplo, e o tooltip lista as receitas que usam ele: as suas primeiro, coloridas pela skill que ainda dão, depois as dos seus outros personagens. Das profissões que você abriu uma vez em cada personagem. Opções > Tooltips de itens (ligado).",
      } },
    { v = "0.3.0",
      en = {
        "**Favorite recipes:** mark a recipe with the game's own star (your bags, for example). When your bags have every material, Julius tells you in chat and with a \"Ready to craft\" card on screen, even with the profession window closed.",
        "**Windows fit your monitor:** on a smaller screen the window shrinks to fit and stays on screen.",
        "**What's new** window redesigned.",
      },
      pt = {
        "**Receitas favoritas:** marque uma receita com a estrela do próprio jogo (suas bolsas, por exemplo). Quando as bolsas tiverem todo o material, o Julius avisa no chat e com um card \"Pronto para fazer\" na tela, mesmo com a janela da profissão fechada.",
        "**Janelas cabem no monitor:** numa tela menor a janela diminui para caber e fica dentro da tela.",
        "Janela de **novidades** redesenhada.",
      } },
    { v = "0.2.0",
      en = {
        "**Julius mode:** only the cheapest way up - one recipe to craft, one to learn. No Auction House (unless \"Julius with 4 jobs\").",
        "**At the trainer** Julius opens too: what to learn now, then the next skill steps.",
        "**Up to which skill a recipe gives points** (yellow / green / grey), with SkillUp Forever installed (optional); the grey point alone without it.",
        "A recipe is suggested to learn only when it becomes the next one to craft (better colour or cheaper).",
        "Materials under each recipe (have/need, bank icon), click a material you can craft to open its recipe.",
        "Alliance / Horde theme, \"Only my bags\" filter, always in front of other windows.",
      },
      pt = {
        "**Modo Julius:** só o jeito mais barato de subir - uma receita para criar, uma para aprender. Sem Casa de Leilões (a não ser com \"Julius com 4 empregos\").",
        "**No treinador** o Julius abre também: o que aprender agora, e os próximos degraus de skill.",
        "**Até que skill uma receita dá pontos** (amarela / verde / cinza), com o SkillUp Forever instalado (opcional); sem ele, só o ponto cinza.",
        "Uma receita só é sugerida para aprender quando vira a próxima a criar (cor melhor ou mais barata).",
        "Materiais embaixo de cada receita (tem/precisa, ícone do banco); clique num material que você cria para abrir a receita dele.",
        "Tema Aliança / Horda, filtro \"Só das bolsas\", sempre à frente das outras janelas.",
      } },
}

local function Version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, "Version") or "?"
end

-- the notes with Julius's line on top of every version
local function WithJulius()
    local out = {}
    for i, n in ipairs(ns.NOTES) do
        local e = { v = n.v, en = { ns.JULIUS_LINE.en }, pt = { ns.JULIUS_LINE.pt } }
        for _, l in ipairs(n.en or {}) do e.en[#e.en + 1] = l end
        for _, l in ipairs(n.pt or {}) do e.pt[#e.pt + 1] = l end
        out[i] = e
    end
    return out
end

function ns:ShowWhatsNew(force)
    local UI = MilkshaksonUI
    if not (UI and UI.WhatsNew) then return end
    UI:WhatsNew({ title = "Julius Profession", addon = ADDON, accent = ns.Theme and ns.Theme:Get().accent, version = Version(), notes = WithJulius(),
        db = ns.db, lang = ns.localeCode, force = force })
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function()
    f:UnregisterAllEvents()
    ns:ShowWhatsNew(false)
end)
